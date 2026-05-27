# pretty-mermaid 범용 스킬 테스트 절차

## 🎯 목표
하나의 `pretty-mermaid` 스킬을 **마스터 위치 한 곳에 두고** Claude Code와 Codex가 **동일한 SKILL.md와 동일한 렌더 스크립트를 공유**하는 구조가 실제로 양쪽에서 동작하는지 직접 확인한다.

## 📐 검증 구조
```
~/.agents/skills/pretty-mermaid    ← 마스터 (실체)
    ↑                ↑
    └ symlink        └ symlink
    │                │
~/.claude/skills/    ~/.codex/skills/
pretty-mermaid       pretty-mermaid
    ↑                ↑
    │                │
  Claude Code      Codex
```

## 📁 준비된 파일
- `~/skill-test/flow-diagram.mmd` — 위 구조를 그림으로 표현한 mermaid 소스
- `~/skill-test/skill-link.sh` — 심볼릭 등록/해제 스크립트
- 마스터 스킬: `~/.agents/skills/pretty-mermaid` (이미 설치됨)
- Claude Code 심볼릭: `~/.claude/skills/pretty-mermaid` → 마스터 (이미 연결됨)
- Codex 심볼릭: **아직 없음 — 1단계에서 만든다**

---

## 1단계 — Codex에 pretty-mermaid 자동 등록 (vercel skills CLI 사용)

Vercel `skills` CLI는 `-a <agent>` 옵션으로 **타겟 에이전트를 명시하면 해당 도구 디렉토리에 자동으로 symlink를 생성**한다. (공식 README의 Supported Agents 표에 Codex의 글로벌 경로가 `~/.codex/skills/`로 명시되어 있음)

터미널에서:
```bash
npx skills add imxv/pretty-mermaid-skills --skill pretty-mermaid -a codex -g -y
```

옵션 의미:
| 옵션 | 의미 |
|---|---|
| `imxv/pretty-mermaid-skills` | GitHub `owner/repo` shorthand |
| `--skill pretty-mermaid` | 그 레포의 `pretty-mermaid` 스킬만 선택 |
| `-a codex` | **타겟 에이전트 = Codex** |
| `-g` | 글로벌 (`~/.codex/skills/`)에 설치 |
| `-y` | 확인 프롬프트 자동 yes |

확인 (예상 출력: 첫 글자 `l` = symlink, 마스터로 연결):
```bash
ls -la ~/.codex/skills/pretty-mermaid
# lrwxrwxrwx ... pretty-mermaid -> /home/faeqsu10/.agents/skills/pretty-mermaid
```

> 💡 만약 자동 방식이 작동하지 않거나 오류가 나면 수동 폴백:
> ```bash
> ln -s ~/.agents/skills/pretty-mermaid ~/.codex/skills/pretty-mermaid
> ```

### 🔍 이 단계의 검증 가치
- 처음 설치 시(`Agent detected — installing non-interactively`)는 호출자 에이전트(Claude Code)만 자동 symlink 됐고, Codex는 빠졌음
- 명시적으로 `-a codex`를 주면 CLI가 정상적으로 Codex 위치에 symlink를 생성하는지 직접 확인 가능
- 처음부터 `-a claude-code -a codex` 또는 `--all`로 설치했더라면 한 번에 양쪽 등록 가능했음

---

## 2단계 — Claude Code(이 채팅창)에서 렌더 요청

대표님이 **현재 보고 있는 이 Claude Code 세션**에 그대로 입력:

> `~/skill-test/flow-diagram.mmd`를 pretty-mermaid 스킬로 렌더해줘.
> tokyo-night 테마 SVG로, 출력은 `~/skill-test/claude-output.svg`.
> 추가로 ASCII 버전도 `~/skill-test/claude-output.txt`로 만들어줘.

기대 결과:
- Claude가 pretty-mermaid 스킬을 인지하고 호출
- `~/skill-test/claude-output.svg`와 `claude-output.txt` 생성

---

## 3단계 — Codex에서 렌더 요청 (비대화형이 가장 쉬움)

별도 터미널에서:
```bash
codex exec --skip-git-repo-check "~/skill-test/flow-diagram.mmd 파일을 pretty-mermaid 스킬을 이용해 tokyo-night 테마 SVG로 렌더해줘. 출력 파일은 /home/faeqsu10/skill-test/codex-output.svg. 추가로 ASCII 버전도 /home/faeqsu10/skill-test/codex-output.txt로 만들어. 작업이 끝나면 'done' 한 줄만 출력해."
```

> 인터랙티브로 하고 싶으면 그냥 `codex` 입력 후 같은 요청.

기대 결과:
- `~/skill-test/codex-output.svg`, `codex-output.txt` 생성

---

## 4단계 — 결과 비교 (양쪽이 동일한 마스터를 썼다는 증명)

```bash
# 파일 존재 확인
ls -la ~/skill-test/*.svg ~/skill-test/*.txt

# 양쪽이 같은 마스터 스크립트를 썼다면 SVG는 바이트 단위로 동일해야 함
sha256sum ~/skill-test/claude-output.svg ~/skill-test/codex-output.svg
sha256sum ~/skill-test/claude-output.txt ~/skill-test/codex-output.txt

# ASCII 결과 시각 비교
diff ~/skill-test/claude-output.txt ~/skill-test/codex-output.txt && echo "→ ASCII 출력 완전 동일"
```

**판정**:
- ✅ SHA가 양쪽 동일 → 마스터 한 곳을 양쪽이 공유한다는 확정 증거
- ⚠️ SVG SHA가 다르면 → 둘 중 하나가 다른 옵션(테마/포맷)으로 렌더했을 가능성. ASCII가 같으면 마스터 공유 자체는 OK.

---

## 5단계 — (선택) 마스터를 수정하면 양쪽 즉시 반영되는지 확인

마스터의 SKILL.md를 한 줄 수정:
```bash
echo "# TEST EDIT $(date)" >> ~/.agents/skills/pretty-mermaid/SKILL.md
```

Claude Code와 Codex 양쪽에서 같은 수정이 즉시 보임:
```bash
tail -1 ~/.claude/skills/pretty-mermaid/SKILL.md
tail -1 ~/.codex/skills/pretty-mermaid/SKILL.md
# 둘 다 같은 라인이 나오면 ✓
```

확인 후 원복:
```bash
# 추가한 마지막 줄 제거
sed -i '$ d' ~/.agents/skills/pretty-mermaid/SKILL.md
```

---

## 🧹 정리

테스트만 끝내고 Codex 연결은 **유지하고 싶다**면 아무것도 안 해도 됨. 그게 본래 목적임.

테스트 출력물만 지우려면:
```bash
rm ~/skill-test/claude-output.* ~/skill-test/codex-output.*
```

Codex 심볼릭까지 원복하려면:
```bash
# 공식 CLI 방식 (권장)
npx skills remove pretty-mermaid -a codex -g -y

# 또는 수동
rm ~/.codex/skills/pretty-mermaid
```

`~/skill-test/` 전체를 지우려면:
```bash
rm -rf ~/skill-test/
```

---

## 💡 이 절차로 검증되는 것
1. **마스터 단일화**: 스킬 실체는 한 곳(`~/.agents/skills/`)에만 둠
2. **심볼릭 공유**: 각 도구별 디렉토리에는 심볼릭만
3. **수정 일관성**: 마스터 수정 시 양쪽 즉시 반영
4. **양쪽 도구 인식**: Claude Code와 Codex가 같은 SKILL.md를 동일하게 읽음
5. **렌더 결과 동일성**: 같은 스크립트를 호출하므로 출력도 동일
