---
name: hello-test
description: 범용 스킬 관리 검증용 더미 스킬. 마스터 디렉토리에 실체를 두고 Claude Code와 Codex에 심볼릭 링크로 노출되는 방식이 정상 동작하는지 확인하기 위한 테스트 스킬.
---

# Hello Test Skill (v2 - 마스터에서 수정됨)

마스터 디렉토리의 스킬이 양쪽 도구에서 동일하게 인식되는지 확인하기 위한 더미 스킬이다.

## 동작

이 스킬이 호출되면 다음 메시지를 출력한다:

> Hello from the master skill directory! (version 1)

## 확인 포인트

- 마스터에서 이 파일을 수정하면 Claude Code와 Codex 양쪽에서 즉시 반영되어야 한다.
- 두 도구 모두 동일한 SKILL.md를 읽는다.
