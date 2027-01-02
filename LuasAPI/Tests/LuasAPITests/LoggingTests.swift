//
//  Created by Roland Gropmair on 08/03/2025.
//

import Foundation
import Testing

@testable import LuasAPI

struct LoggingTests {

  let mock = MockPrintable()

  init() {
    mock.reset()
  }

  @Test func myPrint_printsOneItem() throws {
    let line = #line + 1
    myPrint("first item", line: line, printFunction: mock)

    #if DEBUG
    #expect(mock.calledMethods == [.printItemsSeparatorTerminatorCalled])
    #expect(mock.assignedParameters == [.items, .separator, .terminator])
    let items = mock.items

    try #require(items.count == 1)
    #expect(items.first!.hasSuffix("LoggingTests.myPrint_printsOneItem():\(line) first item"))
    #expect(mock.terminator == "\n")
    #expect(mock.separator == " ")
    #else
    #expect(mock.calledMethods.isEmpty)
    #expect(mock.items.isEmpty)
    #endif
  }

  @Test func myPrint_printsTwoItems() throws {
    let line = #line + 1
    myPrint("first item", "second item", line: line, printFunction: mock)

    #if DEBUG
    #expect(mock.calledMethods == [.printItemsSeparatorTerminatorCalled])
    #expect(mock.assignedParameters == [.items, .separator, .terminator])
    let items = mock.items

    try #require(items.count == 2)
    #expect(items[0].hasSuffix("LoggingTests.myPrint_printsTwoItems():\(line) first item"))
    #expect(items[1].hasSuffix("LoggingTests.myPrint_printsTwoItems():\(line) second item"))
    #expect(mock.terminator == "\n")
    #expect(mock.separator == " ")
    #else
    #expect(mock.calledMethods.isEmpty)
    #expect(mock.items.isEmpty)
    #endif
  }
}
