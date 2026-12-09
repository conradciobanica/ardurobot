// This file is distributed under the MIT License <https://mit-license.org>

import Network

extension IPv4Address {

  var cleanString: String {
    var octets: [String] = []
    var iterator = rawValue.makeIterator()

    while let byte = iterator.next() {
      let octet = UInt8(byte)
      octets.append(String(octet))
    }

    return octets.joined(separator: ".")
  }
}

extension IPv6Address {

  var cleanString: String {
    var hextets: [String] = []
    var iterator = rawValue.makeIterator()

    // Iterate 2 bytes at a time
    while let high = iterator.next(), let low = iterator.next() {
      let value = (UInt16(high) << 8) | UInt16(low)
      hextets.append(String(value, radix: 16))
    }

    return hextets.joined(separator: ":")
  }
}
