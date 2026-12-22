class_name RunConfig
extends RefCounted

## 기획서 8장 '핵심 검증 과제'를 게임 안에서 바로 바꿔 비교하기 위한 스위치.

enum Board { SINGLE, DOUBLE }
enum Reroll { FIXED_1, INCREASING, FIXED_5 }

## 5x3 보드 1개 / 2개(8자 트랙)
var board: Board = Board.SINGLE
## 상점 새로고침 비용: 1골드 고정 / 누를 때마다 +1(전투마다 초기화) / 5골드 고정
var reroll: Reroll = Reroll.FIXED_1
## 웨이브 도중 유닛 이동 허용
var move_in_battle: bool = false
## 전투마다 황금 타일 확정 등장 (테스트용)
var force_gold_tile: bool = false
