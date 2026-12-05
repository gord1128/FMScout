import SwiftUI

/// AI 로 무언가 보내기 전에 **한 번만** 묻는다.
///
/// 보내는 자리가 둘이다 — 대시보드의 질문과 리포트의 브리핑. 각자 물으면 문구가 갈리고,
/// 한쪽만 고치는 날이 온다. 여기 하나로 모은다.
///
/// **물음표를 그대로 둔다.** 확인창은 이 앱에서 물음표를 쓰는 유일한 자리다(`DESIGN.md` §2).
@MainActor
func askingFirst(_ model: AppModel,
                 _ confirm: ConfirmPresenter,
                 run action: @escaping () -> Void) {
    guard !model.aiConsented else { action(); return }
    let provider = model.provider
    confirm(FMConfirm(
        title: "스쿼드 내용을 \(provider.company)에 보낼까요?",
        // 파괴적인 조작이 아니라 `FMConfirm.message` 의 「되돌릴 수 없음」을 쓰지 않는다.
        // 대신 **무엇이 나가는지**를 문장 하나에 사실 하나씩 적는다.
        // 동의는 제공자마다 따로라(`AppModel.aiConsented`) 제공자를 바꾸면 이 물음이 다시 뜬다.
        message: Text("""
        질문과 스쿼드 요약이 \(provider.displayName) API로 나감. 능력치·계약·재정이 들어 있음. \
        나머지 화면은 전부 이 기계 안에서 셈. 이 물음은 보내는 곳마다 한 번만 뜸.
        """),
        verb: "보내기",
        destructive: false,
        accessibilityVerb: "스쿼드 내용 보내기") {
            model.grantAIConsent()
            action()
        })
}
