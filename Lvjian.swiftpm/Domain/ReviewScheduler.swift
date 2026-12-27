import Foundation

/// R/S/D（轻量 FSRS）更新逻辑。界面按 v0.3 展示，但每次评分都同步写入 S / D / dueAt / reps / lapses。
enum ReviewScheduler {
    static func retrievability(_ state: ReviewState?, now: Int) -> Double {
        guard let state = state, state.stability > 0.0 else { return 0.0 }
        guard let last = state.lastReviewAt else { return 0.0 }
        let deltaDays = Double(max(now - last, 0)) / Double(Scoring.dayMs)
        return pow(0.9, deltaDays / state.stability)
    }

    /// 一次评分的完整更新（纯函数）。`elapsedMs` 为真实作答毫秒，`now` 为评分时刻的 epoch ms。
    static func apply(prev: ReviewState?, grade: Grade, elapsedMs: Int, now: Int, cardId: String = "") -> ReviewState {
        let c = Scoring.speedFactor(elapsedMs)
        var base = prev ?? ReviewState(cardId: cardId)
        if base.cardId.isEmpty { base.cardId = cardId }
        let r = retrievability(base, now: now)
        let m0 = grade.m0
        let sRaw: Double
        if base.stability <= 0.0 {
            sRaw = grade.s0 * c
        } else {
            sRaw = base.stability * (m0 * c) * (1.0 + 0.6 * (1.0 - r)) * (1.1 - 0.5 * base.difficulty)
        }
        let sNew = min(max(sRaw, 0.5), 180.0)
        let dd = grade.deltaD + (c <= 0.75 ? 0.03 : 0.0)
        let dNew = min(max(base.difficulty + dd, 0.05), 0.95)
        base.stability = sNew
        base.difficulty = dNew
        base.lastGrade = grade.key
        base.lastReviewAt = now
        base.dueAt = now + Int(sNew * Double(Scoring.dayMs))
        base.reps += 1
        if grade == .forgot { base.lapses += 1 }
        base.lastMs = elapsedMs
        return base
    }
}

/// 错点本 / 统计读取的 v0.3 口径辅助函数。
enum MasteryScores {
    /// 单卡当前有效得分（未学 = 0）。
    static func cardScore(_ state: ReviewState?) -> Double {
        guard let state = state, let grade = Grade.fromKey(state.lastGrade) else { return 0.0 }
        return Scoring.score(grade, state.lastMs)
    }

    static func gradeOf(_ state: ReviewState?) -> Grade? {
        Grade.fromKey(state?.lastGrade)
    }
}
