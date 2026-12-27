import Foundation

private enum TestFailure: Error, CustomStringConvertible {
    case expectation(String)

    var description: String {
        switch self {
        case .expectation(let message):
            return message
        }
    }
}

private func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() {
        throw TestFailure.expectation(message)
    }
}

@main
private struct IncomingBrowserURLTests {
    private static func testSharedText() throws {
        let text = URL(string: "reynard://open?text=C%2B%2B%20%26%20Swift")!
        try expect(IncomingBrowserURL.sharedText(text) == "C++ & Swift", "shared text escaping")
        try expect(IncomingBrowserURL.resolve(text) == nil, "shared text must not be navigable")
        for raw in ["reynard://open?text=%20", "reynard://other?text=abc",
                    "reynard://open?text=abc&url=file:///etc", "reynard://open?text=" + String(repeating: "a", count: 4097)] {
            try expect(IncomingBrowserURL.sharedText(URL(string: raw)!) == nil, "invalid text payload")
        }
    }

    static func main() throws {
        try testSharedText()
        try testTabDomains()
        try testIconScopes()
        try testDirectWebURLs()
        try testWrappedWebURLs()
        try testUnsafeSchemesAreRejected()
        try testInvalidWebURLsAreRejected()
        try testMultipleContextsAreDeterministic()
        try testPermissionOriginIsolation()
        try testTLDTypoCorrection()
        print("IncomingBrowserURLTests: all tests passed")
    }

    private static func testIconScopes() throws {
        let origin = "https://example.org:8443"
        let page = URL(string: origin + "/News/Item?value=1#section")!
        let icon = URL(string: origin + "/News/favicon.png")!
        try expect(URLUtils.faviconLookupKeys(for: page) == [origin + "/News/Item", origin + "/News", origin],
                   "favicon path order and origin")
        try expect(URLUtils.faviconScopeKey(for: page, iconURL: icon) == origin + "/News", "shared directory")
        let external = URL(string: "https://cdn.example.org/News/icon.png")!
        try expect(URLUtils.faviconScopeKey(for: page, iconURL: external) == origin, "external icon")
        let deep = URL(string: origin + String(repeating: "/x", count: 200) + "/index.html")!
        let keys = URLUtils.faviconLookupKeys(for: deep)
        try expect(keys.count == 33 && keys.last == origin, "bounded path traversal")
        try expect(keys.first == URLUtils.faviconScopeKey(for: deep, iconURL: deep), "deep cache round trip")
        let oversized = URL(string: origin + String(repeating: "/x", count: 2049))!
        try expect(URLUtils.faviconLookupKeys(for: oversized) == [origin], "oversized icon path")
        try expect(URLUtils.faviconScopeKey(for: oversized, iconURL: icon) == origin, "oversized storage key")
    }

    private static func testTabDomains() throws {
        func domain(_ host: String) -> String? {
            URLUtils.highLevelDomain(fromHost: host) { ["com", "uk", "co.uk"].contains($0) }
        }
        try expect(domain("cdn.news.example.co.uk") == "example.co.uk", "multipart suffix")
        try expect(domain("www.example.com") == "example.com", "normal suffix")
        try expect(domain("127.0.0.1") == "127.0.0.1", "IPv4 literal")
        try expect(domain("::1") == "::1", "IPv6 literal")
        try expect(domain("localhost") == nil, "unclassified host")
        try expect(domain(String(repeating: "a.", count: 130) + "com") == nil, "oversized host")
    }

    private static func testPermissionOriginIsolation() throws {
        let a = URLUtils.permissionOrigin(from: "https://Example.COM/path")
        let b = URLUtils.permissionOrigin(from: "https://example.com:8443/path")
        let c = URLUtils.permissionOrigin(from: "http://example.com")
        try expect(a == "https://example.com", "HTTPS origin normalization failed")
        try expect(b == "https://example.com:8443", "Non-default port must be retained")
        try expect(c == "http://example.com", "HTTP scheme must remain distinct")
        try expect(a != b && a != c && b != c, "Permissions must not cross origins")
        try expect(URLUtils.permissionOrigin(from: "https://example.com:443") == a, "HTTPS default port was not normalized")
        try expect(URLUtils.permissionOrigin(from: "http://example.com:80") == c, "HTTP default port was not normalized")
        try expect(URLUtils.permissionOrigin(from: "example.com") == nil, "Bare host cannot grant permissions")
        try expect(URLUtils.permissionOrigin(from: "file:///private/test") == nil, "File URLs must not grant web permissions")
        try expect(URLUtils.permissionOrigin(from: "https://[::1]:8443/path") == "https://[::1]:8443", "IPv6 origin normalization failed")
    }

    private static func testDirectWebURLs() throws {
        let secureURL = URL(string: "https://example.com/path?q=one#result")!
        let insecureURL = URL(string: "http://localhost:8080/status")!

        try expect(IncomingBrowserURL.resolve(secureURL) == secureURL, "A direct HTTPS URL was changed or rejected")
        try expect(IncomingBrowserURL.resolve(insecureURL) == insecureURL, "A direct HTTP URL was changed or rejected")
    }

    private static func testWrappedWebURLs() throws {
        var components = URLComponents()
        components.scheme = "reynard"
        components.host = "open"
        components.queryItems = [
            URLQueryItem(name: "url", value: "https://example.com/a path?q=中文"),
        ]
        let wrappedURL = components.url!
        let resolvedURL = IncomingBrowserURL.resolve(wrappedURL)
        let resolvedComponents = resolvedURL.flatMap {
            URLComponents(url: $0, resolvingAgainstBaseURL: false)
        }

        try expect(resolvedURL?.scheme == "https", "A wrapped HTTPS URL was rejected")
        try expect(resolvedURL?.host == "example.com", "A wrapped HTTPS URL resolved to the wrong host")
        try expect(
            resolvedComponents?.queryItems?.first(where: { $0.name == "q" })?.value == "中文",
            "A wrapped HTTPS URL lost its query"
        )
    }

    private static func testUnsafeSchemesAreRejected() throws {
        for value in [
            "file:///private/etc/passwd",
            "javascript:alert(1)",
            "data:text/html,test",
            "ftp://example.com/file",
        ] {
            try expect(
                IncomingBrowserURL.resolve(URL(string: value)!) == nil,
                "An unsafe incoming scheme was accepted: \(value)"
            )

            var components = URLComponents()
            components.scheme = "reynard"
            components.host = "open"
            components.queryItems = [URLQueryItem(name: "url", value: value)]
            try expect(
                IncomingBrowserURL.resolve(components.url!) == nil,
                "A wrapped unsafe scheme was accepted: \(value)"
            )
        }
    }

    private static func testInvalidWebURLsAreRejected() throws {
        try expect(
            IncomingBrowserURL.resolve(URL(string: "https:///missing-host")!) == nil,
            "An HTTPS URL without a host was accepted"
        )
        try expect(
            IncomingBrowserURL.resolve(URL(string: "reynard://open")!) == nil,
            "A wrapper without a URL was accepted"
        )
        try expect(
            IncomingBrowserURL.resolve(URL(string: "reynard://open?url=not-a-url")!) == nil,
            "A malformed wrapped URL was accepted"
        )
    }

    private static func testMultipleContextsAreDeterministic() throws {
        let later = URL(string: "https://z.example/path")!
        let earlier = URL(string: "https://a.example/path")!
        let rejected = URL(string: "file:///tmp/ignored")!

        try expect(
            IncomingBrowserURL.firstResolvedURL(in: [later, rejected, earlier]) == earlier,
            "Multiple incoming contexts did not resolve deterministically"
        )
    }
    private static func testTLDTypoCorrection() throws {
        try expect(URLUtils.fixTLDTypo(in: "example.con") == "example.com", "A .con typo was not corrected")
        try expect(
            URLUtils.fixTLDTypo(in: "https://Example.ORG/a?b=c") == "https://Example.ORG/a?b=c",
            "A valid URL was changed"
        )
        try expect(
            URLUtils.fixTLDTypo(in: "http://example.rog:8080/path") == "http://example.org:8080/path",
            "Port and path were not kept when correcting a TLD"
        )
        try expect(URLUtils.fixTLDTypo(in: "ftp://example.con") == "ftp://example.con", "A non-web scheme was rewritten")
        try expect(URLUtils.fixTLDTypo(in: "localhost:3000") == "localhost:3000", "A host without a TLD was rewritten")
        try expect(
            URLUtils.permissionOrigin(from: URLUtils.fixTLDTypo(in: "https://example.cpm")) == "https://example.com",
            "A corrected URL does not map to the corrected permission origin"
        )
    }
}
