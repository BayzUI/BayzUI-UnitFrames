# v1.0.1

### 한국어
- 오그리마 등 대도시에서 아군 캐릭터 이름표가 누락되던 3가지 원인(0-alpha 덮어쓰기, 아군 이름표 40개 상한, 프레임 0 미캐시 이름)을 수정해 아군 이름표 상한을 120개로 확장하고 안정적으로 표시합니다.
- 위협 수준 미터기 직업 색상 오류, 유령 밝기(`ffxDeath`) 재접속 후 복원 실패, 유휴 상태 타이머 상시 동작, 준비 확인 창 비약·버프 실시간 갱신 누락을 수정했습니다.
- 전투 진입 시 Ctrl+드래그 및 휠 단축키 정리와 공용 디자인·설정을 개선했습니다.

### English
- Fixed three causes of missing friendly overhead names in crowded cities (zero-alpha overwrite, 40-plate cap raised to 120, and frame-0 uncached name retry).
- Fixed Threat Meter class colors, bright-ghost (`ffxDeath`) restore across reloads, idle Threat Meter clock usage, and live Elixir/raid-buff updates in Readiness.
- Hardened combat cleanup for Ctrl-drag and mousewheel override bindings and unified UI styling.
