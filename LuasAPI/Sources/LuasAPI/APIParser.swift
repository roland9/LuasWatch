//
//  Created by Roland Gropmair on 19/08/2019.
//  Copyright © 2019 mApps.ie. All rights reserved.
//

import Foundation
import OSLog

struct APIParser {

  static let logger = Logger(subsystem: "LuasAPI", category: "APIParser")

  class MessageParser: NSObject, NodeParser {
    weak var delegateStack: ParserDelegateStack?
    var result: String?

    private var message: String?

    override init() {}

    func parser(_ parser: XMLParser, foundCharacters string: String) {
      logger.debug("📄 \(String( describing: string))")
      // fix: in some cases the parser calls this delegate back twice,
      // e.g. with input 'No service Stephen’s Green – Beechwood. See news',
      // the second time has '’s Green – Beechwood. See news'
      // -> so we need to concatenate what we receive
      message = (message ?? "") + string
    }

    func parser(
      _ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?
    ) {
      logger.debug("📄 \(self.classForCoder) message: \(String( describing: self.message))")
      result = message
      delegateStack?.pop()
    }
  }

  class DirectionParser: NSObject, NodeParser {
    var result: [Train]? = []
    weak var delegateStack: ParserDelegateStack?

    var hasInvalidTram = false
    var direction: String

    init(direction: String) {
      self.direction = direction
    }

    func parser(
      _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?,
      attributes attributeDict: [String: String] = [:]
    ) {
      logger.debug("🔛 \(self.classForCoder) parsing \(elementName) attributeDict \(attributeDict)")

      guard elementName == "tram",
        let due = attributeDict["dueMins"]?.trimmingCharacters(in: .whitespacesAndNewlines),
        !due.isEmpty else { return }
      guard let destination = attributeDict["destination"]?.trimmingCharacters(in: .whitespacesAndNewlines),
        !destination.isEmpty else {
        hasInvalidTram = true
        return
      }
      guard destination != "No trams forecast" else { return }
      result?.append(Train(destination: destination, direction: direction, dueTime: due))
    }

    func parser(
      _ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?
    ) {
      if elementName == "direction" {
        delegateStack?.pop()
      }
    }

  }

  class StopInfoParser: NSObject, NodeParser {
    weak var delegateStack: ParserDelegateStack?
    var result: TrainsByDirection?

    private var started = false
    private let trainStation: TrainStation

    private let messageParser = MessageParser()
    private let directionsInboundParser = DirectionParser(direction: "Inbound")
    private let directionsOutboundParser = DirectionParser(direction: "Outbound")

    init(trainStation: TrainStation) {
      self.trainStation = trainStation
    }

    func parser(
      _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]
    ) {
      logger.debug("\(self.classForCoder) parsing \(elementName) attributeDict \(attributeDict)")

      if !started {
        guard elementName == "stopInfo" else {
          parser.abortParsing()
          return
        }
        started = true
        return
      }
      switch elementName {
      case "message":
          delegateStack?.push(messageParser)

      case "direction":

        if attributeDict["name"] == "Inbound" {
          delegateStack?.push(directionsInboundParser)

        } else if attributeDict["name"] == "Outbound" {
          delegateStack?.push(directionsOutboundParser)
        }

      default:
          break
      }
    }

    func parser(
      _ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?
    ) {

      guard elementName == "stopInfo" else { return }
      if directionsInboundParser.hasInvalidTram || directionsOutboundParser.hasInvalidTram,
        directionsInboundParser.result?.isEmpty == true, directionsOutboundParser.result?.isEmpty == true {
        parser.abortParsing()
        return
      }
      result =
        TrainsByDirection(
          station: trainStation,
          inbound: directionsInboundParser.result ?? [],
          outbound: directionsOutboundParser.result ?? [],
          message: messageParser.result)

      delegateStack?.pop()
    }
  }

  public static func parse(xml: Data, for trainStation: TrainStation) throws -> TrainsByDirection {
    let xmlParser = XMLParser(data: xml)
    let delegateStack = ParserDelegateStack(xmlParser: xmlParser)
    let stopInfoParser = StopInfoParser(trainStation: trainStation)
    delegateStack.push(stopInfoParser)

    // The delegate back-references are weak so failed parses can release the stack.
    let parsed = withExtendedLifetime(delegateStack) { xmlParser.parse() }
    if parsed, let result = stopInfoParser.result {
      return result
    } else {
      throw APIError.invalidXML(
        "Error parsing XML: " + (xmlParser.parserError?.localizedDescription ?? ""))
    }
  }
}
