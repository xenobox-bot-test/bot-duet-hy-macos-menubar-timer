import Foundation

struct OncePerDay {
    let defaults: UserDefaults
    let key: String
    let hour: Int
    let timeZone: () -> TimeZone

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone()
        return calendar
    }

    func isDue(at now: Date) -> Bool {
        defaults.string(forKey: key) != name(of: now) && calendar.component(.hour, from: now) >= hour
    }

    func finish(at now: Date) {
        defaults.set(name(of: now), forKey: key)
    }

    private func name(of now: Date) -> String {
        let day = DueDay(now, timeZone: timeZone())
        return "\(day.year)-\(day.month)-\(day.day)"
    }
}
