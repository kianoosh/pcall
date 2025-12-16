//
//  main.swift
//  pcall
//
//  Created by kianoosh on 9/25/1404 AP.
//

import Foundation

enum CLIError: Error {
    case invalidArgument(String)
}

func printUsage() {
    let usage = """
pcall - localized calendar printer

Usage:
  pcall [options]

Options:
  -y, --year YEAR         Year (default: current year)
  -m, --month MONTH       Month 1-12 (default: current month)
  -l, --locale LOCALE     Locale identifier (e.g. en_US, fa_IR). Defaults to system locale.
  -c, --calendar CAL      Calendar type: gregorian (default), persian, buddhist, islamic, islamicCivil, hebrew, iso8601
  -n, --months N          Number of months to print starting from the specified month (default: 1)
  -a, --all               Print the whole year (equivalent to -n 12 for the provided year/month)
  -h, --help              Show this help message

Examples:
  pcall -y 2025 -m 12 -l en_US -c gregorian
  pcall -y 1404 -m 7 -l fa_IR -c persian
  pcall -y 2025 -m 1 -n 3     # print Jan/Feb/Mar 2025
  pcall -y 2025 -a           # print entire year 2025
"""
    print(usage)
}

func parseArgs(_ args: [String]) throws -> (year: Int, month: Int, localeID: String?, calendarID: String, months: Int) {
    var year: Int?
    var month: Int?
    var localeID: String?
    // Default calendar changed to Persian
    var calendarID = "persian"
    var months = 1
    var i = 0
    while i < args.count {
        let arg = args[i]
        switch arg {
        case "-y", "--year":
            i += 1
            guard i < args.count, let y = Int(args[i]) else { throw CLIError.invalidArgument("Missing or invalid value for \(arg)") }
            year = y
        case "-m", "--month":
            i += 1
            guard i < args.count, let m = Int(args[i]), (1...12).contains(m) else { throw CLIError.invalidArgument("Missing or invalid value for \(arg) — expected 1..12") }
            month = m
        case "-l", "--locale":
            i += 1
            guard i < args.count else { throw CLIError.invalidArgument("Missing value for \(arg)") }
            localeID = args[i]
        case "-c", "--calendar":
            i += 1
            guard i < args.count else { throw CLIError.invalidArgument("Missing value for \(arg)") }
            calendarID = args[i].lowercased()
        case "-n", "--months":
            i += 1
            guard i < args.count, let n = Int(args[i]), n > 0 else { throw CLIError.invalidArgument("Missing or invalid value for \(arg) — expected a positive integer") }
            months = n
        case "-a", "--all":
            months = 12
        case "-h", "--help":
            printUsage()
            exit(0)
        default:
            throw CLIError.invalidArgument("Unknown argument: \(arg)")
        }
        i += 1
    }
    
    // defaults from current date using the selected calendar (so default month/year are in Persian unless overridden)
    let now = Date()
    let selectedCalendar = Calendar(identifier: calendarIdentifier(from: calendarID))
    let comps = selectedCalendar.dateComponents([.year, .month], from: now)
    let resolvedYear = year ?? comps.year!
    let resolvedMonth = month ?? comps.month!
    return (resolvedYear, resolvedMonth, localeID, calendarID, months)
}

func calendarIdentifier(from string: String) -> Calendar.Identifier {
    switch string.lowercased() {
    case "gregorian", "greg": return .gregorian
    case "persian", "jalali": return .persian
    case "buddhist": return .buddhist
    case "islamic": return .islamic
    case "islamiccivil": return .islamicCivil
    case "hebrew": return .hebrew
    case "iso8601", "iso": return .iso8601
    default: return .gregorian
    }
}

func localizedWeekdaySymbols(calendar: Calendar, locale: Locale) -> [String] {
    let df = DateFormatter()
    df.locale = locale
    df.calendar = calendar
    // shortWeekdaySymbols returns Sun..Sat in the calendar's locale order (Sunday-based). We'll rotate according to calendar.firstWeekday
    var symbols = df.shortWeekdaySymbols
    // DateFormatter.shortWeekdaySymbols gives array starting from Sunday (in Gregorian) but order may differ across OS versions; to be safe, use calendar.weekdaySymbols alignment.
    if symbols?.count != 7 {
        symbols = df.weekdaySymbols
    }
    // rotate so that first element corresponds to calendar.firstWeekday
    let first = calendar.firstWeekday // 1..7 where 1 is Sunday in many locales
    // Convert to 0-based index assuming DateFormatter array is Sunday=0
    let startIndex = (first - 1 + 7) % 7
    var rotated: [String] = []
    for i in 0..<7 {
        rotated.append((symbols?[(startIndex + i) % 7])!)
    }
    return rotated
}

func printMonth(year: Int, month: Int, calendar: Calendar, locale: Locale) {
    var cal = calendar
    cal.locale = locale
    
    var comps = DateComponents()
    comps.calendar = cal
    comps.year = year
    comps.month = month
    comps.day = 1
    
    guard let firstOfMonth = cal.date(from: comps) else {
        print("Unable to create date for year=\(year) month=\(month) using calendar=\(calendar.identifier)")
        return
    }
    
    guard let range = cal.range(of: .day, in: .month, for: firstOfMonth) else {
        print("Unable to determine days in month")
        return
    }
    let daysInMonth = range.count
    
    // Determine weekday of first day in calendar's numbering (1..7)
    let firstWeekdayOfMonth = cal.component(.weekday, from: firstOfMonth) // 1..7
    
    // Build localized month-year header
    let headerFormatter = DateFormatter()
    headerFormatter.calendar = cal
    headerFormatter.locale = locale
    headerFormatter.dateFormat = "LLLL yyyy"
    let header = headerFormatter.string(from: firstOfMonth)
    
    // Prepare weekday symbols aligned to calendar.firstWeekday
    let weekHeads = localizedWeekdaySymbols(calendar: cal, locale: locale)
    
    // Print header centered in width
    let columnWidth = 3
    let totalWidth = 7 * (columnWidth + 1) - 1 // spaces between columns
    let paddedHeader: String
    if header.count >= totalWidth {
        paddedHeader = header
    } else {
        let pad = (totalWidth - header.count) / 2
        paddedHeader = String(repeating: " ", count: pad) + header
    }
    print(paddedHeader)
    
    // Print weekday header
    var weekdayLine = ""
    for (i, wd) in weekHeads.enumerated() {
        let token = wd.count > columnWidth ? String(wd.prefix(2)) : wd
        let padded = token.padding(toLength: columnWidth, withPad: " ", startingAt: 0)
        weekdayLine += padded
        if i < 6 { weekdayLine += " " }
    }
    print(weekdayLine)
    
    // Calculate starting offset: how many blanks before day 1
    // We need to map firstWeekdayOfMonth (1..7) into position relative to calendar.firstWeekday
    let startIndex = (cal.firstWeekday - 1 + 7) % 7 // 0-based
    let firstPos = (firstWeekdayOfMonth - 1 + 7) % 7
    // offset = number of leading empty slots
    let offset = (firstPos - startIndex + 7) % 7
    
    // Print days
    // We'll build each week as an array of fixed-width cells so adding ANSI escape codes for highlighting
    // doesn't break alignment (we pad the visible content to `columnWidth` and then wrap it).
    let visibleCellWidth = columnWidth
    
    // Determine today's date in the target calendar so we can highlight if it falls in this month
    let todayComps = cal.dateComponents([.year, .month, .day], from: Date())
    let todayYear = todayComps.year
    let todayMonth = todayComps.month
    let todayDay = todayComps.day
    
    var weeks: [[String]] = []
    // start first week with offset blank cells
    var currentWeek: [String] = []
    for _ in 0..<offset {
        currentWeek.append(String(repeating: " ", count: visibleCellWidth))
    }
    
    for day in 1...daysInMonth {
        // Visible padded token (this determines alignment)
        let visible = String(day).padding(toLength: visibleCellWidth, withPad: " ", startingAt: 0)
        var cell = visible
        // Highlight if this is today in the same calendar
        if todayYear == year && todayMonth == month && todayDay == day {
            // Use reverse video (invert) for highlight; reset afterwards
            let startSeq = "\u{001B}[7m"
            let resetSeq = "\u{001B}[0m"
            cell = startSeq + visible + resetSeq
        }
        
        currentWeek.append(cell)
        
        if currentWeek.count == 7 {
            weeks.append(currentWeek)
            currentWeek = []
        }
    }
    
    // If last week not full, pad with blanks
    if !currentWeek.isEmpty {
        while currentWeek.count < 7 {
            currentWeek.append(String(repeating: " ", count: visibleCellWidth))
        }
        weeks.append(currentWeek)
    }
    
    // Print each week joining cells with a single space
    for wk in weeks {
        print(wk.joined(separator: " "))
    }
}

// New helper: print a sequence of months starting at given year/month for `count` months.
func printMonths(startYear: Int, startMonth: Int, count: Int, calendar: Calendar, locale: Locale) {
    guard count > 0 else { return }
    var cal = calendar
    cal.locale = locale
    
    var startComps = DateComponents()
    startComps.calendar = cal
    startComps.year = startYear
    startComps.month = startMonth
    startComps.day = 1
    
    guard let startDate = cal.date(from: startComps) else {
        print("Unable to create starting date for year=\(startYear) month=\(startMonth)")
        return
    }
    
    for i in 0..<count {
        guard let d = cal.date(byAdding: .month, value: i, to: startDate) else { break }
        let comps = cal.dateComponents([.year, .month], from: d)
        if let y = comps.year, let m = comps.month {
            printMonth(year: y, month: m, calendar: calendar, locale: locale)
            if i < count - 1 { print("") }
        }
    }
}

// Main
let rawArgs = Array(CommandLine.arguments.dropFirst())

do {
    let parsed = try parseArgs(rawArgs)
    
    let calID = calendarIdentifier(from: parsed.calendarID)
    var calendar = Calendar(identifier: calID)
    // Try to preserve region/locale-aware firstWeekday by using user's current calendar's firstWeekday
    calendar.firstWeekday = Calendar.current.firstWeekday
    
    let localeID = parsed.localeID ?? Locale.current.identifier
    let locale = Locale(identifier: localeID)
    
    // Print months
    printMonths(startYear: parsed.year, startMonth: parsed.month, count: parsed.months, calendar: calendar, locale: locale)
} catch CLIError.invalidArgument(let msg) {
    print("Error: \(msg)\n")
    printUsage()
    exit(1)
} catch {
    print("Unexpected error: \(error)")
    exit(2)
}
