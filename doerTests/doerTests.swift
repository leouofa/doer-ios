import Foundation
import Testing
@testable import doer

struct EndpointConfigTests {
    @Test func normalizesURLs() {
        #expect(EndpointConfig.normalizeURL("http://localhost:3000/") == "http://localhost:3000")
        #expect(EndpointConfig.normalizeURL("localhost:3000") == "http://localhost:3000")
        #expect(EndpointConfig.normalizeURL("  https://doer.example.com/api/v1/  ") == "https://doer.example.com")
        #expect(EndpointConfig.normalizeURL("192.168.1.25:3010/api/v1") == "http://192.168.1.25:3010")
        #expect(EndpointConfig.normalizeURL("   ") == "")
    }

    @Test func validatesEndpoints() {
        #expect(EndpointConfig.isValidEndpoint("http://localhost:3000"))
        #expect(EndpointConfig.isValidEndpoint("https://tasks.internal"))
        #expect(EndpointConfig.isValidEndpoint("10.0.0.5:3010"))
        #expect(!EndpointConfig.isValidEndpoint(""))
        #expect(!EndpointConfig.isValidEndpoint("ftp://example.com"))
    }

    @Test func resolvesRelativeAndAbsoluteURLs() {
        let relative = EndpointConfig.resolveURL("/rails/active_storage/blobs/123/file.png", baseURL: "http://host:3000/")
        #expect(relative?.absoluteString == "http://host:3000/rails/active_storage/blobs/123/file.png")

        let absolute = EndpointConfig.resolveURL("https://cdn.example.com/file.png", baseURL: "http://host:3000")
        #expect(absolute?.absoluteString == "https://cdn.example.com/file.png")
    }

    @Test func persistsBaseURLAndSavedHosts() {
        let suiteName = "doer.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(EndpointConfig.loadBaseURL(userDefaults: defaults) == EndpointConfig.defaultHost)
        EndpointConfig.saveBaseURL("192.168.1.50:3010/", userDefaults: defaults)
        #expect(EndpointConfig.loadBaseURL(userDefaults: defaults) == "http://192.168.1.50:3010")

        let updated = EndpointConfig.addSavedHost("https://doer.local/api/v1", userDefaults: defaults)
        #expect(updated.first == "https://doer.local")
        #expect(updated.contains(EndpointConfig.defaultHost))
        #expect(updated.contains(EndpointConfig.secondaryPresetHost))

        let afterRemoval = EndpointConfig.removeSavedHost("https://doer.local", userDefaults: defaults)
        #expect(!afterRemoval.contains("https://doer.local"))
    }
}

struct ChecklistParserTests {
    @Test func parsesChecklistIgnoringCodeBlocks() {
        let markdown = """
        # Tasks
        - [ ] First
        - [x] Second
        ```md
        - [ ] Inside code block
        ```
        * [ ] Third
          - [X] Indented done
        """

        let items = ChecklistParser.parseItems(markdown)
        #expect(items.count == 4)
        #expect(items[0].text == "First")
        #expect(!items[0].completed)
        #expect(items[1].completed)
        #expect(items[2].bullet == "* ")
        #expect(items[3].indent == "  ")
        #expect(items[3].completed)

        let progress = ChecklistParser.progress(markdown)
        #expect(progress.completed == 2)
        #expect(progress.total == 4)
    }

    @Test func togglesItemPreservingBulletIndentAndTrailingNewline() {
        let markdown = "  * [ ] Keep indent\n- [x] Done item\n"
        let toggled = ChecklistParser.toggleItem(in: markdown, at: 0)
        #expect(toggled != nil)
        #expect(toggled?.item.completed == true)
        #expect(toggled?.markdown == "  * [x] Keep indent\n- [x] Done item\n")

        let toggledBack = ChecklistParser.toggleItem(in: toggled!.markdown, at: 0)
        #expect(toggledBack?.item.completed == false)
        #expect(toggledBack?.markdown == markdown)
    }

    @Test func appendsTasksWithAndWithoutSectionHeader() {
        let base = "## Today\n- [ ] Task A\n\n## Later\n- [ ] Task B\n"
        let appendedToExisting = ChecklistParser.appendToChecklist(
            currentMarkdown: base,
            items: ["Task C"],
            sectionHeader: "Today"
        )
        #expect(appendedToExisting == "## Today\n- [ ] Task A\n- [ ] Task C\n\n## Later\n- [ ] Task B\n")

        let appendedToNew = ChecklistParser.appendToChecklist(
            currentMarkdown: "- [ ] First\n",
            items: ["[ ] Second"],
            sectionHeader: "Backlog"
        )
        #expect(appendedToNew == "- [ ] First\n\n## Backlog\n- [ ] Second\n")
    }

    @Test func extractsUniqueHeadings() {
        let markdown = "# Alpha\n## Beta\n```sh\n# Not a heading\n```\n### beta\n## Gamma"
        #expect(ChecklistParser.extractHeadings(markdown) == ["Alpha", "Beta", "Gamma"])
    }
}

struct DoerModelsTests {
    @Test func encodesTodoListInputProjectIDModes() throws {
        let encoder = JSONEncoder()

        let omitData = try encoder.encode(TodoListInput(title: "Keep project", body: "hi", projectID: .omit))
        let omitJSON = try JSONSerialization.jsonObject(with: omitData) as? [String: Any]
        #expect(omitJSON?.keys.contains("project_id") == false)

        let nullData = try encoder.encode(TodoListInput(title: "Move standalone", projectID: .null))
        let nullJSON = try JSONSerialization.jsonObject(with: nullData) as? [String: Any]
        #expect(nullJSON?.keys.contains("project_id") == true)
        #expect(nullJSON?["project_id"] is NSNull)

        let valueData = try encoder.encode(TodoListInput(title: "Assign project", projectID: .value(42)))
        let valueJSON = try JSONSerialization.jsonObject(with: valueData) as? [String: Any]
        #expect(valueJSON?["project_id"] as? Int == 42)
    }

    @Test func sortsStandardAndPinnedListsDifferently() {
        let listA = TodoList(id: 1, title: "Zebra", pinned: true, pinnedPosition: 0)
        let listB = TodoList(id: 2, title: "Alpha", pinned: true, pinnedPosition: 1)
        let listC = TodoList(id: 3, title: "Beta", pinned: false)

        let standard = TodoListSorting.sortedStandard([listC, listA, listB])
        #expect(standard.map(\.id) == [2, 1, 3])

        let pinned = TodoListSorting.sortedPinned([listB, listA])
        #expect(pinned.map(\.id) == [1, 2])
    }
}

final class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

@Suite(.serialized)
struct DoerAPIClientTests {
    private func makeClient() -> DoerAPIClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return DoerAPIClient(baseURL: "http://mock.local:3000", session: URLSession(configuration: config))
    }

    @Test func sendsUnauthenticatedRequestsAndPaginates() async throws {
        var capturedOffsets: [String] = []
        var authHeaders: [String?] = []

        MockURLProtocol.handler = { request in
            authHeaders.append(request.value(forHTTPHeaderField: "Authorization"))
            let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)
            let offset = components?.queryItems?.first(where: { $0.name == "offset" })?.value ?? "0"
            capturedOffsets.append(offset)

            let payload: String
            if offset == "0" {
                payload = """
                {
                  "todo_lists": [{"id": 1, "title": "First", "pinned": false, "attachments_count": 0}],
                  "meta": {"limit": 100, "offset": 0, "total_count": 2}
                }
                """
            } else {
                payload = """
                {
                  "todo_lists": [{"id": 2, "title": "Second", "pinned": true, "attachments_count": 1}],
                  "meta": {"limit": 100, "offset": 1, "total_count": 2}
                }
                """
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data(payload.utf8))
        }

        let client = makeClient()
        let lists = try await client.listTodoLists()
        #expect(lists.map(\.id) == [1, 2])
        #expect(capturedOffsets == ["0", "1"])
        #expect(authHeaders.allSatisfy { $0 == nil })
    }

    @Test func parsesAPIErrorDetails() async {
        MockURLProtocol.handler = { request in
            let payload = #"{"error":"Validation failed","details":["Title can't be blank"]}"#
            let response = HTTPURLResponse(url: request.url!, statusCode: 422, httpVersion: nil, headerFields: nil)!
            return (response, Data(payload.utf8))
        }

        let client = makeClient()
        do {
            _ = try await client.getStats()
            Issue.record("Expected error to be thrown")
        } catch let error as DoerAPIError {
            #expect(error.localizedDescription.contains("422"))
            #expect(error.localizedDescription.contains("Title can't be blank"))
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test func uploadsMultipartFilesUsingFilesArrayField() async throws {
        var capturedContentType: String?
        var capturedBody: Data?

        MockURLProtocol.handler = { request in
            capturedContentType = request.value(forHTTPHeaderField: "Content-Type")
            if let body = request.httpBody {
                capturedBody = body
            } else if let stream = request.httpBodyStream {
                stream.open()
                defer { stream.close() }
                var data = Data()
                var buffer = [UInt8](repeating: 0, count: 1024)
                while stream.hasBytesAvailable {
                    let count = stream.read(&buffer, maxLength: buffer.count)
                    if count > 0 {
                        data.append(buffer, count: count)
                    } else {
                        break
                    }
                }
                capturedBody = data
            }
            let payload = #"{"status":"ok","attachments":[{"id":9,"filename":"note.txt","byte_size":5,"url":"/files/9"}]}"#
            let response = HTTPURLResponse(url: request.url!, statusCode: 201, httpVersion: nil, headerFields: nil)!
            return (response, Data(payload.utf8))
        }

        let client = makeClient()
        let uploaded = try await client.uploadAttachments(
            todoListID: 7,
            files: [UploadFile(filename: "note.txt", contentType: "text/plain", data: Data("hello".utf8))]
        )

        #expect(uploaded.count == 1)
        #expect(capturedContentType?.hasPrefix("multipart/form-data; boundary=") == true)
        let bodyString = String(data: capturedBody ?? Data(), encoding: .utf8) ?? ""
        #expect(bodyString.contains(#"name="files[]"; filename="note.txt""#))
        #expect(bodyString.contains("hello"))
    }
}
