// =========================================================
// 업무일지 AI 작성 — Supabase Edge Function (Deno)
//
// 앱이 간단한 메모를 보내면 Claude API로 자세한 업무일지를 만들어 돌려줍니다.
// API 키는 Supabase의 비밀값(ANTHROPIC_API_KEY)에만 저장되고 브라우저로는 나가지 않습니다.
//
// 배포: Supabase 대시보드 › Edge Functions › Deploy a new function › Via Editor
//       이름을 worklog 로 하고 이 파일 내용을 붙여넣은 뒤 Deploy
// 비밀값: Edge Functions › Secrets 에 ANTHROPIC_API_KEY 추가
// (JWT 검증은 켠 채로 두세요 — 로그인한 사용자만 호출할 수 있게 합니다)
// =========================================================
import Anthropic from "npm:@anthropic-ai/sdk@1.9.0";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });

const SYSTEM = `당신은 한국 회사원의 업무일지 작성을 돕는 비서입니다. 사용자가 짧게 적은 "오늘 한 일" 메모를, 회사에 그대로 제출할 수 있는 정돈되고 충실한 업무일지로 다시 씁니다.

지켜야 할 것:
- 메모에 적힌 업무만 다룹니다. 메모에 없는 새 업무·회의·숫자·사람 이름·거래처·결과를 지어내지 않습니다. 업무일지는 나중에 상사나 동료가 확인하는 기록이라, 사실이 아닌 내용이 들어가면 작성자가 곤란해집니다.
- 각 업무를 그 일을 하려면 보통 거치는 과정(사전 준비, 확인, 진행, 정리, 공유 등)과 목적을 담아 구체적인 업무 용어로 풀어 씁니다. 메모만으로 알 수 없는 세부 사실은 단정하지 말고 일반적인 표현으로 씁니다.
- 결과가 메모에 없으면 "진행", "검토 완료" 정도로만 쓰고 성과를 부풀리지 않습니다.
- 회사 문서 말투를 씁니다. 개조식은 "~함", "~완료" 같은 명사형 종결, 서술형은 "~하였음" 종결입니다.
- 메모장, 메신저, 메일에 그대로 붙여 넣을 수 있게 일반 텍스트로만 씁니다. 마크다운 기호(#, **, 표, 코드 블록)는 쓰지 않고, 머리 기호는 ■, -, 1. 만 씁니다.
- 업무일지 본문만 출력합니다. 앞뒤에 설명이나 인사말을 붙이지 않습니다.`;

const LENGTH: Record<string, string> = {
  normal: "업무마다 2~3줄로 씁니다.",
  long: "업무마다 3~5줄로, 목적과 진행 과정을 나누어 자세히 씁니다.",
  xlong: "업무마다 5~7줄로, 목적·진행 과정·결과(또는 진행 상황)·후속 조치를 나누어 아주 자세히 씁니다.",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json(405, { error: "POST만 지원해요." });

  const apiKey = Deno.env.get("ANTHROPIC_API_KEY");
  if (!apiKey) return json(500, { error: "Supabase Edge Function 비밀값에 ANTHROPIC_API_KEY가 없어요." });

  let body: { notes?: string; date?: string; style?: string; length?: string; tomorrow?: string };
  try { body = await req.json(); } catch { return json(400, { error: "요청 형식이 올바르지 않아요." }); }
  const notes = (body.notes ?? "").trim();
  if (!notes) return json(400, { error: "오늘 한 일을 한 줄 이상 적어 주세요." });
  if (notes.length > 6000) return json(400, { error: "메모가 너무 길어요. 6,000자 이하로 줄여 주세요." });

  const style = body.style === "prose" ? "서술형 (업무별 문단, ~하였음 종결)" : "개조식 (■ 큰 제목, 1. 업무, - 세부 내용)";
  const length = LENGTH[body.length ?? "long"] ?? LENGTH.long;
  const prompt = [
    `날짜: ${body.date ?? ""}`,
    `형식: ${style}`,
    `분량: ${length}`,
    `구성: "■ 금일 업무 내용"${body.tomorrow ? ', "■ 익일 예정 업무"' : ""} 순서로 쓰고, 맨 위에 "[업무일지] 날짜" 한 줄을 둡니다.`,
    body.tomorrow ? `<tomorrow>\n${body.tomorrow}\n</tomorrow>\n익일 예정 업무는 위 목록만 정리해서 씁니다.` : "",
    `<notes>\n${notes}\n</notes>`,
  ].filter(Boolean).join("\n\n");

  const client = new Anthropic({ apiKey });
  try {
    const response = await client.beta.messages.create({
      model: "claude-opus-5-5",
      max_tokens: 16000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default", // 안전 분류기가 거절하면 서버가 다른 모델로 자동 재시도
      system: SYSTEM,
      messages: [{ role: "user", content: prompt }],
    });

    if (response.stop_reason === "refusal") {
      return json(422, { error: "AI가 이 내용으로는 작성하지 않았어요. 메모를 바꿔서 다시 시도해 주세요." });
    }
    const text = response.content
      .filter((b) => b.type === "text")
      .map((b) => (b as { text: string }).text)
      .join("")
      .trim();
    if (!text) return json(502, { error: "AI 응답이 비어 있어요. 다시 시도해 주세요." });
    return json(200, { text, truncated: response.stop_reason === "max_tokens" });
  } catch (error) {
    if (error instanceof Anthropic.AuthenticationError) return json(500, { error: "Anthropic API 키가 올바르지 않아요. Supabase 비밀값을 확인해 주세요." });
    if (error instanceof Anthropic.PermissionDeniedError) return json(500, { error: "이 API 키로는 모델을 쓸 수 없어요. Anthropic 콘솔에서 결제·권한을 확인해 주세요." });
    if (error instanceof Anthropic.RateLimitError) return json(429, { error: "요청이 많아요. 잠시 후 다시 시도해 주세요." });
    if (error instanceof Anthropic.BadRequestError) return json(400, { error: `요청 오류: ${error.message}` });
    if (error instanceof Anthropic.APIConnectionError) return json(502, { error: "AI 서버에 연결하지 못했어요. 잠시 후 다시 시도해 주세요." });
    if (error instanceof Anthropic.APIError) return json(502, { error: `AI 서버 오류(${error.status}). 잠시 후 다시 시도해 주세요.` });
    return json(500, { error: "알 수 없는 오류가 났어요." });
  }
});
