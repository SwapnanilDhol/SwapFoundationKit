/*****************************************************************************
 * ExchangeRateXMLCollector.swift
 * SwapFoundationKit
 *****************************************************************************
 * Copyright (c) 2025 Swapnanil Dhol. All rights reserved.
 *
 * Authors: Swapnanil Dhol <swapnanildhol # gmail.com>
 *
 * Refer to the COPYING file of the official project for license.
 *****************************************************************************/

import Foundation

/// Collects the `<Cube currency="…" rate="…"/>` pairs of an ECB rates document while it is
/// parsed. `XMLParser` calls its delegate synchronously inside `parse()`, so once `parse()`
/// returns every pair is here, in document order, ready to be applied in one step.
final class ExchangeRateXMLCollector: NSObject, XMLParserDelegate {
    private(set) var pairs: [(currency: String, rate: String)] = []

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        guard elementName == "Cube", let currency = attributeDict["currency"], let rate = attributeDict["rate"] else { return }
        pairs.append((currency, rate))
    }
}
