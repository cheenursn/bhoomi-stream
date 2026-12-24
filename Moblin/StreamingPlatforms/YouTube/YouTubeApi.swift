import Foundation

struct YouTubeApiLiveBroadcastThumbnail: Codable {
    let url: String
}

struct YouTubeApiLiveBroadcastThumbnails: Codable {
    let `default`: YouTubeApiLiveBroadcastThumbnail
}

struct YouTubeApiLiveBroadcastSnippet: Codable {
    let title: String
    let thumbnails: YouTubeApiLiveBroadcastThumbnails
    let scheduledStartTime: String?
}

struct YouTubeApiLiveBroadcastStatus: Codable {
    let privacyStatus: String
    let lifeCycleStatus: String?

    func visibility() -> YouTubeApiLiveBroadcaseVisibility? {
        YouTubeApiLiveBroadcaseVisibility(rawValue: privacyStatus)
    }
}

struct YouTubeApiLiveBroadcastContentDetails: Codable {
    let boundStreamId: String?
    let enableAutoStart: Bool
    let enableAutoStop: Bool
}

struct YouTubeApiLiveBroadcast: Codable, Identifiable {
    let id: String
    let snippet: YouTubeApiLiveBroadcastSnippet
    let status: YouTubeApiLiveBroadcastStatus
    let contentDetails: YouTubeApiLiveBroadcastContentDetails
}

struct YouTubeApiLiveStreamIngestInfo: Codable {
    let streamName: String
    let ingestionAddress: String
}

struct YouTubeApiLiveStreamCdn: Codable {
    let ingestionInfo: YouTubeApiLiveStreamIngestInfo
}

struct YouTubeApiLiveStreamHealth: Codable {
    let status: String?
}

struct YouTubeApiLiveStreamStatus: Codable {
    let streamStatus: String?
    let healthStatus: YouTubeApiLiveStreamHealth?
}

struct YouTubeApiLiveStream: Codable {
    let id: String
    let cdn: YouTubeApiLiveStreamCdn
    let status: YouTubeApiLiveStreamStatus?
}

struct YouTubeApiLiveStreamsListResponse: Codable {
    let items: [YouTubeApiLiveStream]
}

private func serialize(_ value: Any) -> Data {
    (try? JSONSerialization.data(withJSONObject: value))!
}

enum YouTubeApiLiveBroadcaseVisibility: String, Codable, CaseIterable {
    case `public`
    case `private`
    case unlisted

    func toString() -> String {
        switch self {
        case .public:
            String(localized: "Public")
        case .private:
            String(localized: "Private")
        case .unlisted:
            String(localized: "Unlisted")
        }
    }
}

struct YouTubeApiListVideoStreamingDetails: Codable {
    let concurrentViewers: String?
    let actualStartTime: String?
    let actualEndTime: String?
    let activeLiveChatId: String?

    func isLive() -> Bool {
        actualStartTime != nil && actualEndTime == nil
    }
}

struct YouTubeApiListVideo: Codable {
    let liveStreamingDetails: YouTubeApiListVideoStreamingDetails
}

struct YouTubeApiListVideosResponse: Codable {
    let items: [YouTubeApiListVideo]
}

struct YouTubeApiVideoTitleSnippet: Codable {
    let title: String
}

struct YouTubeApiVideoTitle: Codable {
    let snippet: YouTubeApiVideoTitleSnippet
}

struct YouTubeApiVideoTitlesResponse: Codable {
    let items: [YouTubeApiVideoTitle]
}

struct YouTubeApiVideoSnippet: Codable {
    let title: String
    let description: String?
    let categoryId: String?
    let tags: [String]?
}

struct YouTubeApiVideoDetails: Codable {
    let snippet: YouTubeApiVideoSnippet
    let liveStreamingDetails: YouTubeApiListVideoStreamingDetails?
}

struct YouTubeApiVideoDetailsResponse: Codable {
    let items: [YouTubeApiVideoDetails]
}

struct YouTubeApiVideoStatistics: Codable {
    let viewCount: String?
    let likeCount: String?
    let commentCount: String?
}

struct YouTubeApiVideoStatsItem: Codable {
    let statistics: YouTubeApiVideoStatistics?
    let liveStreamingDetails: YouTubeApiListVideoStreamingDetails?
}

struct YouTubeApiVideoStatsResponse: Codable {
    let items: [YouTubeApiVideoStatsItem]
}

struct YouTubeApiLiveBroadcastListResponse: Codable {
    let items: [YouTubeApiLiveBroadcast]
}

struct YouTubeApiChannelSnippet: Codable {
    let customUrl: String?
}

struct YouTubeApiChannel: Codable {
    let snippet: YouTubeApiChannelSnippet
}

struct YouTubeApiChannelListResponse: Codable {
    let items: [YouTubeApiChannel]
}

@MainActor
class YouTubeApi {
    private let accessToken: String
    var onUnauthorized: (() -> Void)?

    init(accessToken: String) {
        self.accessToken = accessToken
    }

    func listVideos(
        videoIds: String,
        onCompleted: @escaping (NetworkResponse<YouTubeApiListVideosResponse>) -> Void
    ) {
        let subPath = makeUrl("videos", [
            ("part", "liveStreamingDetails"),
            ("id", videoIds),
        ])
        doGet(subPath: subPath) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(YouTubeApiListVideosResponse.self, from: data) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func listVideoStats(videoId: String,
                        onCompleted: @escaping (NetworkResponse<YouTubeApiVideoStatsResponse>) -> Void)
    {
        let subPath = makeUrl("videos", [
            ("part", "statistics,liveStreamingDetails"),
            ("id", videoId),
        ])
        doGet(subPath: subPath) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(YouTubeApiVideoStatsResponse.self, from: data) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func listVideoTitles(
        videoIds: String,
        onCompleted: @escaping (NetworkResponse<YouTubeApiVideoTitlesResponse>) -> Void
    ) {
        doGet(subPath: makeUrl("videos", [("part", "snippet"), ("id", videoIds)])) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(YouTubeApiVideoTitlesResponse.self, from: data) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func listLiveBroadcasts(
        status: String,
        onCompleted: @escaping (NetworkResponse<YouTubeApiLiveBroadcastListResponse>)
            -> Void
    ) {
        let subPath = makeUrl("liveBroadcasts", [
            ("part", "snippet,contentDetails,status"),
            ("broadcastStatus", status),
            ("broadcastType", "all"),
        ])
        doGet(subPath: subPath) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(
                    YouTubeApiLiveBroadcastListResponse.self,
                    from: data
                ) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func insertLiveBroadcast(title: String,
                             visibility: YouTubeApiLiveBroadcaseVisibility,
                             autoStop: Bool,
                             onCompleted: @escaping (NetworkResponse<YouTubeApiLiveBroadcast>) -> Void)
    {
        let subPath = makeUrl("liveBroadcasts", [("part", "snippet,contentDetails,status")])
        let body: [String: Any] = [
            "snippet": [
                "title": title,
                "scheduledStartTime": Date().ISO8601Format(),
            ],
            "status": [
                "privacyStatus": visibility.rawValue,
                "selfDeclaredMadeForKids": false,
            ],
            "contentDetails": [
                "enableAutoStart": true,
                "enableAutoStop": autoStop,
            ],
        ]
        doPost(subPath: subPath, body: serialize(body)) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(YouTubeApiLiveBroadcast.self, from: data) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func insertLiveBroadcast(details: YouTubeBroadcastDetails,
                             text: YouTubeBroadcastText,
                             startTime: Date,
                             onCompleted: @escaping (NetworkResponse<YouTubeApiLiveBroadcast>) -> Void)
    {
        let subPath = makeUrl("liveBroadcasts", [("part", "snippet,contentDetails,status")])
        let body: [String: Any] = [
            "snippet": [
                "title": text.title,
                "description": text.description,
                "scheduledStartTime": startTime.ISO8601Format(),
            ],
            "status": [
                "privacyStatus": details.visibility.rawValue,
                "selfDeclaredMadeForKids": details.madeForKids,
            ],
            "contentDetails": [
                "enableAutoStart": details.testFirst ? false : details.autoStart,
                "enableAutoStop": false,
                "enableDvr": details.dvr,
                "latencyPreference": details.latency.rawValue,
                "monitorStream": [
                    "enableMonitorStream": details.testFirst,
                    "broadcastStreamDelayMs": 0,
                ],
            ],
        ]
        doPost(subPath: subPath, body: serialize(body)) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(YouTubeApiLiveBroadcast.self, from: data) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func setThumbnail(videoId: String, jpeg: Data, onCompleted: @escaping (Bool) -> Void) {
        guard let url = URL(string: "https://www.googleapis.com/upload/youtube/v3/thumbnails/set?videoId=\(videoId)")
        else {
            onCompleted(false)
            return
        }
        var request = createRequest(url: url, method: "POST")
        request.setContentType("image/jpeg")
        request.httpBody = jpeg
        doRequest(request) {
            if case .success = $0 {
                onCompleted(true)
            } else {
                onCompleted(false)
            }
        }
    }

    func startVideoUpload(title: String,
                          description: String,
                          categoryId: String,
                          tags: [String],
                          visibility: YouTubeApiLiveBroadcaseVisibility,
                          madeForKids: Bool,
                          size: UInt64,
                          onCompleted: @escaping (NetworkResponse<URL>) -> Void)
    {
        guard let url = URL(string: "https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status")
        else {
            onCompleted(.error)
            return
        }
        let body: [String: Any] = [
            "snippet": [
                "title": title,
                "description": description,
                "categoryId": categoryId,
                "tags": tags,
            ],
            "status": [
                "privacyStatus": visibility.rawValue,
                "selfDeclaredMadeForKids": madeForKids,
            ],
        ]
        var request = createRequest(url: url, method: "POST", json: true)
        request.setValue("video/mp4", forHTTPHeaderField: "X-Upload-Content-Type")
        request.setValue(String(size), forHTTPHeaderField: "X-Upload-Content-Length")
        request.httpBody = serialize(body)
        httpRequest(request: request) { data, response, error in
            guard error == nil, let http = response?.http, http.isSuccessful,
                  let location = http.value(forHTTPHeaderField: "Location"),
                  let uploadUrl = URL(string: location)
            else {
                if let data, let text = String(bytes: data, encoding: .utf8) {
                    logger.info("youtube-api: Upload start failed: \(text)")
                }
                if response?.http?.isUnauthorized == true {
                    self.onUnauthorized?()
                    onCompleted(.authError)
                } else {
                    onCompleted(.error)
                }
                return
            }
            onCompleted(.success(uploadUrl))
        }
    }

    func makeVideoUploadRequest(url: URL, offset: UInt64, size: UInt64, wifiOnly: Bool) -> URLRequest {
        var request = createRequest(url: url, method: "PUT")
        request.setContentType("video/mp4")
        request.allowsCellularAccess = !wifiOnly
        if offset > 0 {
            request.setValue("bytes \(offset)-\(size - 1)/\(size)", forHTTPHeaderField: "Content-Range")
        }
        return request
    }

    func queryVideoUpload(url: URL, size: UInt64, onCompleted: @escaping @MainActor (YouTubeUploadProgress) -> Void) {
        var request = createRequest(url: url, method: "PUT")
        request.setValue("bytes */\(size)", forHTTPHeaderField: "Content-Range")
        request.httpBody = Data()
        URLSession.shared.dataTask(with: request) { data, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let range = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Range")
            let progress = youTubeUploadProgress(status: status,
                                                 range: range,
                                                 data: data ?? Data(),
                                                 failed: error != nil)
            DispatchQueue.main.async {
                onCompleted(progress)
            }
        }.resume()
    }

    func updateVideoCategoryAndTags(videoId: String,
                                    title: String,
                                    description: String,
                                    categoryId: String,
                                    tags: [String],
                                    onCompleted: @escaping (Bool) -> Void)
    {
        guard let url = URL(string: "https://youtube.googleapis.com/youtube/v3/videos?part=snippet") else {
            onCompleted(false)
            return
        }
        let body: [String: Any] = [
            "id": videoId,
            "snippet": [
                "title": title,
                "description": description,
                "categoryId": categoryId,
                "tags": tags,
            ],
        ]
        var request = createRequest(url: url, method: "PUT", json: true)
        request.httpBody = serialize(body)
        doRequest(request) {
            if case .success = $0 {
                onCompleted(true)
            } else {
                onCompleted(false)
            }
        }
    }

    func setBroadcastPrivacy(id: String,
                             visibility: YouTubeApiLiveBroadcaseVisibility,
                             madeForKids: Bool,
                             onCompleted: @escaping (Bool) -> Void)
    {
        guard let url = URL(string: "https://youtube.googleapis.com/youtube/v3/liveBroadcasts?part=status") else {
            onCompleted(false)
            return
        }
        let body: [String: Any] = [
            "id": id,
            "status": [
                "privacyStatus": visibility.rawValue,
                "selfDeclaredMadeForKids": madeForKids,
            ],
        ]
        var request = createRequest(url: url, method: "PUT", json: true)
        request.httpBody = serialize(body)
        doRequest(request) {
            if case .success = $0 {
                onCompleted(true)
            } else {
                onCompleted(false)
            }
        }
    }

    func getLiveStream(id: String, onCompleted: @escaping (YouTubeApiLiveStream?) -> Void) {
        let subPath = makeUrl("liveStreams", [
            ("part", "cdn,status"),
            ("id", id),
        ])
        doGet(subPath: subPath) {
            if case let .success(data) = $0,
               let response = try? JSONDecoder().decode(YouTubeApiLiveStreamsListResponse.self, from: data)
            {
                onCompleted(response.items.first)
            } else {
                onCompleted(nil)
            }
        }
    }

    func getVideoDetails(videoId: String, onCompleted: @escaping (YouTubeApiVideoDetails?) -> Void) {
        let subPath = makeUrl("videos", [
            ("part", "snippet,liveStreamingDetails"),
            ("id", videoId),
        ])
        doGet(subPath: subPath) {
            if case let .success(data) = $0,
               let response = try? JSONDecoder().decode(YouTubeApiVideoDetailsResponse.self, from: data)
            {
                onCompleted(response.items.first)
            } else {
                onCompleted(nil)
            }
        }
    }

    func getLiveBroadcast(id: String, onCompleted: @escaping (YouTubeApiLiveBroadcast?) -> Void) {
        let subPath = makeUrl("liveBroadcasts", [
            ("part", "snippet,contentDetails,status"),
            ("id", id),
        ])
        doGet(subPath: subPath) {
            if case let .success(data) = $0,
               let response = try? JSONDecoder().decode(YouTubeApiLiveBroadcastListResponse.self, from: data)
            {
                onCompleted(response.items.first)
            } else {
                onCompleted(nil)
            }
        }
    }

    func listLiveBroadcasts(ids: [String],
                            onCompleted: @escaping (NetworkResponse<YouTubeApiLiveBroadcastListResponse>) -> Void)
    {
        let subPath = makeUrl("liveBroadcasts", [
            ("part", "snippet,contentDetails,status"),
            ("id", ids.joined(separator: ",")),
        ])
        doGet(subPath: subPath) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(
                    YouTubeApiLiveBroadcastListResponse.self,
                    from: data
                ) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func deleteLiveBroadcast(id: String, onCompleted: @escaping (NetworkResponse<Void>) -> Void) {
        let subPath = makeUrl("liveBroadcasts", [("id", id)])
        doDelete(subPath: subPath) {
            switch $0 {
            case .success:
                onCompleted(.success(()))
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func bindLiveBroadcast(boardcastId: String, streamId: String, onCompleted: @escaping (Bool) -> Void) {
        let subPath = makeUrl("liveBroadcasts/bind", [
            ("id", boardcastId),
            ("streamId", streamId),
            ("part", "snippet,contentDetails,status"),
        ])
        doPost(subPath: subPath, body: Data()) {
            switch $0 {
            case .success:
                onCompleted(true)
            default:
                onCompleted(false)
            }
        }
    }

    func unbindLiveBroadcast(id: String, onCompleted: @escaping (Bool) -> Void) {
        let subPath = makeUrl("liveBroadcasts/bind", [
            ("id", id),
            ("part", "snippet,contentDetails,status"),
        ])
        doPost(subPath: subPath, body: Data()) {
            if case .success = $0 {
                onCompleted(true)
            } else {
                onCompleted(false)
            }
        }
    }

    func transitionLiveBroadcast(id: String, status: String, onCompleted: @escaping (Bool) -> Void) {
        let subPath = makeUrl("liveBroadcasts/transition", [
            ("id", id),
            ("broadcastStatus", status),
            ("part", "snippet,contentDetails,status"),
        ])
        doPost(subPath: subPath, body: Data()) {
            switch $0 {
            case .success:
                onCompleted(true)
            default:
                onCompleted(false)
            }
        }
    }

    func listLiveStreams(onCompleted: @escaping (NetworkResponse<YouTubeApiLiveStreamsListResponse>)
        -> Void)
    {
        let subPath = makeUrl("liveStreams", [
            ("part", "snippet,cdn,contentDetails,status"),
            ("mine", "true"),
        ])
        doGet(subPath: subPath) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(
                    YouTubeApiLiveStreamsListResponse.self,
                    from: data
                ) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func listChannels(onCompleted: @escaping (NetworkResponse<YouTubeApiChannelListResponse>) -> Void) {
        let subPath = makeUrl("channels", [
            ("part", "snippet"),
            ("mine", "true"),
        ])
        doGet(subPath: subPath) {
            switch $0 {
            case let .success(data):
                if let response = try? JSONDecoder().decode(
                    YouTubeApiChannelListResponse.self,
                    from: data
                ) {
                    onCompleted(.success(response))
                } else {
                    onCompleted(.error)
                }
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    func insertLiveChatBan(liveChatId: String,
                           channelId: String,
                           duration: Int?,
                           onCompleted: @escaping (NetworkResponse<Void>) -> Void)
    {
        let subPath = makeUrl("liveChat/bans", [("part", "snippet")])
        var snippet: [String: Any] = [
            "liveChatId": liveChatId,
            "bannedUserDetails": [
                "channelId": channelId,
            ],
        ]
        if let duration {
            snippet["type"] = "temporary"
            snippet["banDurationSeconds"] = duration
        } else {
            snippet["type"] = "permanent"
        }
        doPost(subPath: subPath, body: serialize(["snippet": snippet])) {
            switch $0 {
            case .success:
                onCompleted(.success(()))
            case .authError:
                onCompleted(.authError)
            case .error:
                onCompleted(.error)
            }
        }
    }

    private func doGet(subPath: String, onComplete: @escaping ((OperationResult) -> Void)) {
        guard let url = URL(string: "https://youtube.googleapis.com/youtube/v3/\(subPath)") else {
            return
        }
        doRequest(createRequest(url: url, method: "GET"), onComplete)
    }

    private func doPost(subPath: String, body: Data, onComplete: @escaping (OperationResult) -> Void) {
        guard let url = URL(string: "https://youtube.googleapis.com/youtube/v3/\(subPath)") else {
            return
        }
        var request = createRequest(url: url, method: "POST", json: true)
        request.httpBody = body
        doRequest(request, onComplete)
    }

    private func doDelete(subPath: String, onComplete: @escaping ((OperationResult) -> Void)) {
        guard let url = URL(string: "https://youtube.googleapis.com/youtube/v3/\(subPath)") else {
            return
        }
        doRequest(createRequest(url: url, method: "DELETE"), onComplete)
    }

    private func doRequest(_ request: URLRequest, _ onComplete: @escaping (OperationResult) -> Void) {
        httpRequest(request: request) { data, response, error in
            guard error == nil, let data, response?.http?.isSuccessful == true else {
                if let data, let data = String(bytes: data, encoding: .utf8) {
                    logger.info("youtube-api: Error response body: \(data)")
                }
                if response?.http?.isUnauthorized == true {
                    self.onUnauthorized?()
                    onComplete(.authError)
                } else {
                    onComplete(.error)
                }
                return
            }
            onComplete(.success(data))
        }
    }

    private func createRequest(url: URL, method: String, json: Bool = false) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setAuthorization("Bearer \(accessToken)")
        if json {
            request.setContentType("application/json")
        }
        return request
    }
}
