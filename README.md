# 📒 업무노트 (Supabase 연동)

원노트 형식의 업무노트입니다. 메인은 월간 달력이고, 데이터는 Supabase에 저장됩니다.

```
worknote/
├── index.html            ← 앱 (이 파일 하나를 브라우저로 열면 됩니다)
└── supabase/schema.sql   ← DB 테이블 + 보안 정책
```

## 처음 설정 (약 5분)

### 1. Supabase 프로젝트 만들기
1. https://supabase.com 에 로그인하고 **New project**를 누릅니다.
2. 이름과 DB 비밀번호를 정합니다. Region은 **Northeast Asia (Seoul)**을 권장합니다.

### 2. 테이블 만들기
1. 왼쪽 메뉴에서 **SQL Editor**를 엽니다.
2. `supabase/schema.sql` 내용을 전부 붙여넣고 **Run**을 누릅니다.
3. **Table Editor**에서 `todos`, `checklists`, `sections` 테이블이 생겼는지 확인합니다.

### 3. 익명 로그인 켜기 (아이디·비밀번호 없이 쓰기)
1. **Authentication › Sign In / Providers**로 갑니다.
2. **Allow anonymous sign-ins**를 켜고 **Save**를 누릅니다.
3. 이 화면의 **Allow new users to sign up**은 **켜 둔 채로** 두세요.

### 4. 앱 열기
1. `index.html`을 더블클릭해서 Chrome으로 엽니다.
2. 처음 한 번만 **Project URL**과 **anon/publishable 키**를 넣고 **연결하기**를 누릅니다.
   - 키는 **Project Settings › API Keys**에 있습니다.
   - ⚠️ `secret` / `service_role` 키는 넣지 마세요.
   - 파일 안의 `SUPABASE_URL`, `SUPABASE_ANON_KEY`에 직접 적어 두면 이 단계도 사라집니다.
3. 바로 달력이 나옵니다. 아이디, 비밀번호, 이메일이 필요 없습니다.

> ⚠️ **로그인 없이 쓸 때 주의할 점**
> 데이터는 "이 PC의 이 브라우저"에 묶여 있습니다.
> 다음 경우에는 Supabase에 데이터가 남아 있어도 다시 열 수 없게 됩니다.
> - 브라우저의 **쿠키·사이트 데이터 삭제**
> - **시크릿 창** 사용
> - **다른 브라우저나 다른 PC**에서 열기

## 동작 방식
- 화면에 먼저 반영하고, 동시에 Supabase에 저장합니다.
- 사이드바 아래에 `☁️ 동기화됨` / `⏳ 저장 중…` / `⚠️ 동기화 오류` 상태가 표시됩니다.
- 저장에 실패하면 알림이 뜨고, 화면이 서버 상태로 되돌아갑니다.
- 달력은 보고 있는 달의 데이터만 불러옵니다.
- 이전 버전에서 브라우저에 저장했던 데이터가 있으면, 첫 로그인 때 Supabase로 옮길지 물어봅니다.
  원본은 `worknote.v1.backup`으로 브라우저에 남겨 둡니다.

## 테이블
| 테이블 | 내용 |
|---|---|
| `todos` | 달력 날짜별 할 일 (`date`, `text`, `done`, `emoji`, `memo`) |
| `checklists` | 달력 아래쪽 날짜별 체크리스트 |
| `sections` | 사이드바의 사용자 섹션 |

모든 테이블에 `user_id`가 있고, RLS로 본인 데이터만 접근할 수 있습니다.
다른 사람이 같은 파일이나 사이트를 열면 그 사람용 익명 사용자가 따로 만들어지므로, 서로의 데이터는 보이지 않습니다.
