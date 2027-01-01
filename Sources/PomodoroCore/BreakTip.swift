public enum BreakTip {
    public static func text(for phase: SessionPhase, after sessions: [SessionRecord], in strings: Strings = .main) -> String {
        let short = [
            strings("Look into the distance and stretch"),
            strings("Roll your shoulders and turn your neck"),
            strings("Have a glass of water"),
            strings("Close your eyes and breathe slowly"),
            strings("Stretch your wrists and fingers")
        ]
        let long = [
            strings("Take a short walk"),
            strings("Get some fresh air"),
            strings("Leave your desk and have a drink")
        ]
        let tips = phase == .longBreak ? long : short
        let count = sessions.reduce(0) { $1.phase == .focus ? $0 + 1 : $0 }
        return tips[count % tips.count]
    }
}
