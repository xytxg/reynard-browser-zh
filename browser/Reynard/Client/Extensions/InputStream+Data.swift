//
//  InputStream+Data.swift
//  Reynard
//
//  Created by Minh Ton on 4/12/26.
//

import Foundation

extension InputStream {
    /// Reads the whole stream. Returns nil on a read error, or once more than
    /// `maximumLength` bytes arrive, so remote bodies cannot exhaust memory.
    nonisolated func readData(maximumLength: Int = .max) -> Data? {
        open()
        defer { close() }
        
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let count = read(&buffer, maxLength: buffer.count)
            if count < 0 {
                return nil
            }
            if count == 0 {
                return data
            }
            guard count <= maximumLength - data.count else {
                return nil
            }
            data.append(buffer, count: count)
        }
    }
}
