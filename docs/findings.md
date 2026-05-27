# 실측 발견 정리 (2026-05-27)

검증 환경: WSL2 (Ubuntu) on Windows, Claude Code 2.1.147, Codex CLI 0.133.0, `skills` npm CLI v1.5.7.

---

## 발견 1 — Vercel skills CLI v1.5.7의 Codex 자동 등록 한계

### 공식 문서가 말하는 것
[vercel-labs/skills README](https://github.com/vercel-labs/skills)의 **Supported Agents** 표:

| Agent | `--agent` 값 | Project Path | Global Path |
|---|---|---|---|
| Codex | `codex` | `.agents/skills/` | **`~/.codex/skills/`** |

→ CLI가 Codex를 정식 지원하고, 글로벌 설치 시 `~/.codex/skills/`에 등록한다고 명시.

### 실제로 일어난 것
실행 명령:
```bash
npx skills add imxv/pretty-mermaid-skills --skill pretty-mermaid -a codex -g -y
```

CLI 출력 요약:
```
~/.agents/skills/pretty-mermaid
  copy → Codex                       ← "Codex에 copy 완료"라고 표시
```

실제 결과:
- ✅ `~/.agents/skills/pretty-mermaid/` 마스터 갱신 (새로 클론)
- ✅ `~/.agents/.skill-lock.json`에 `pretty-mermaid` 엔트리 등록
- ❌ **`~/.codex/skills/pretty-mermaid` 미생성** — Codex가 실제로 읽는 위치에는 아무것도 없음
- 결과: Codex 인터프리터는 스킬을 인식하지 못함

### 추정 원인
CLI 내부적으로 Codex를 "universal" 그룹(`.agents/skills/`를 프로젝트 경로로 사용하는 도구 그룹)으로 분류해, 글로벌 옵션(`-g`)이 주어져도 `~/.codex/skills/`에는 작성하지 않는 듯. README 표와 실제 동작이 불일치.

### 워크어라운드
```bash
ln -s ~/.agents/skills/pretty-mermaid ~/.codex/skills/pretty-mermaid
```
한 줄로 해결. 마스터를 가리키는 심볼릭이라 마스터 갱신이 자동 반영됨.

### 권장 이슈 제기
이 발견은 vercel-labs/skills에 이슈를 제기할 가치가 있음. 재현 절차는 본 레포의 [`PROCEDURE.md`](../PROCEDURE.md) 그대로.

---

## 발견 2 — SVG는 바이트 단위 동일, ASCII는 환경 의존

### SVG 비교
| 항목 | Claude Code | Codex |
|---|---|---|
| 파일 크기 | 6127 B | 6127 B |
| SHA256 | `84f9a2d115bbe721476bb485e2408bcb9c33b4bcb6b6d64604ec9fb5428d1c28` | **동일** |
| viewBox | `0 0 902.05 285` | 동일 |
| 테마 색상 | `--bg:#1a1b26`, `--accent:#7aa2f7` | 동일 |

→ **두 도구가 같은 마스터 `render.mjs`를 같은 옵션으로 호출**했다는 결정적 증거. 마스터 단일화 패턴의 동등 작동 입증.

### ASCII 비교
| 항목 | Claude Code | Codex |
|---|---|---|
| 파일 크기 | 4565 B | 3150 B |
| 박스 문자 | `┌ ─ ┐ │ └ ─ ┘` (유니코드 박스 드로잉) | `+ - + \| + - +` (순수 ASCII) |
| 화살표 | `▼ ▶` | `v >` |
| 분기 | `├` | `+` |

원인:
- Claude는 호스트 환경(LANG=ko_KR.UTF-8 또는 비슷한 UTF-8 locale)에서 실행 → 유니코드 박스 드로잉 문자 출력
- `codex exec`는 sandbox-write 모드로 격리되어 locale이 단순화됨 → ASCII 폴백
- pretty-mermaid의 ASCII 렌더가 환경의 문자 capability를 감지해 자동 분기하는 것으로 보임

**의미상 동일**: 같은 노드명, 같은 화살표 방향, 같은 라벨. 단지 표기 문자만 다름. 본 검증(마스터 공유)에는 무관.

---

## 발견 3 — 마스터 수정은 양쪽 도구에 즉시 반영됨 (실제 도구 환경에서 재확인)

### 검증
```bash
echo "# TEST EDIT $(date)" >> ~/.agents/skills/pretty-mermaid/SKILL.md
tail -1 ~/.claude/skills/pretty-mermaid/SKILL.md
tail -1 ~/.codex/skills/pretty-mermaid/SKILL.md
```

결과:
```
마스터 추가: # TEST EDIT Wed May 27 23:38:36 KST 2026
Claude 쪽 : # TEST EDIT Wed May 27 23:38:36 KST 2026   ← 동일
Codex  쪽 : # TEST EDIT Wed May 27 23:38:36 KST 2026   ← 동일
```

같은 초 단위 타임스탬프까지 정확히 일치 → 양쪽 도구가 보는 파일이 **사본이 아니라 실시간 마스터 본체**임이 실측으로 확정.

격리 환경(`~/skill-test/master/` + fake 디렉토리)에서 이미 한 번 입증했던 사실을, **실제 도구가 운영되는 위치(`~/.claude/skills/`, `~/.codex/skills/`)에서도 동일하게 작동함**을 재확인.

원상 복구:
```bash
sed -i '$ d' ~/.agents/skills/pretty-mermaid/SKILL.md
```

---

## 발견 4 — `~/.agents/skills/`는 클로드 폴더가 아니다 (오해 정정)

처음에는 `~/.agents/skills/`가 Claude/Anthropic 관련 폴더인 줄 알았으나, 실제로는 **Vercel `skills` npm CLI가 도입한 universal 컨벤션 디렉토리**.

- 2026-03-01에 대표님이 처음 `npx skills add ...`를 실행했을 때 자동 생성됨
- 약 3개월간 13개 스킬이 누적
- Claude Code는 이 마스터에 대한 symlink가 `~/.claude/skills/`에 자동 생성되어 동작
- Codex는 자동 symlink가 누락된 채로 운영되어 왔음 (오늘 발견)

이 디렉토리는 도구가 직접 읽지 않음 — "한 곳에 모아두자"는 컨벤션일 뿐. 각 도구가 자기 `~/.<agent>/skills/`만 직접 읽고, symlink를 통해 마스터를 우회 참조하는 구조.

---

## 운영 룰 (2026-05-27 시점)

```bash
# 새 스킬 설치 (2-step):
npx skills add <owner>/<repo> --skill <name> -g -y
ln -s ~/.agents/skills/<name> ~/.codex/skills/<name>

# 기존 마스터 스킬들을 Codex에 일괄 노출:
for skill in ~/.agents/skills/*/; do
  name=$(basename "$skill")
  [ -e ~/.codex/skills/$name ] || ln -s "$skill" ~/.codex/skills/$name
done
```

향후 vercel-labs/skills가 Codex 자동 등록을 정상화하면 위 2-step이 한 줄로 축약 가능.

---

## 관련 자료
- [`PROCEDURE.md`](../PROCEDURE.md) — 단계별 재현 절차 (1~5단계)
- [`README.md`](../README.md) — 영문 개요
- 옵시디언 daily 노트: `C:\work\projects\llm-wiki\worklog-wiki\raw\daily\2026-0526-0529\0527-AI 에이전트 스킬 범용 관리.md` (배경·맥락·전체 Q&A)
