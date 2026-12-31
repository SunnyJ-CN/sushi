import Foundation

enum Bailian {
  struct Failure: LocalizedError {
    let reason: String
    var errorDescription: String? { reason }
  }
  static func request(prompt: String, key: String) throws -> URLRequest {
    guard !key.isEmpty else { throw Failure(reason: "请先设置北京地域 API Key") }
    guard prompt.count <= 800 else { throw Failure(reason: "配料名称过长，请精简至 800 字以内") }
    let endpoint = URL(
      string: "https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation"
    )!
    var req = URLRequest(url: endpoint, timeoutInterval: 150)
    req.httpMethod = "POST"
    req.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    let payload: [String: Any] = [
      "model": "z-image-turbo",
      "input": ["messages": [["role": "user", "content": [["text": prompt]]]]],
      "parameters": ["size": "1024*1024", "prompt_extend": false] as [String: Any],
    ]
    req.httpBody = try JSONSerialization.data(withJSONObject: payload)
    return req
  }
  static func imageURL(_ data: Data, status: Int) throws -> URL {
    let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    guard status == 200, let output = obj?["output"] as? [String: Any],
      let choices = output["choices"] as? [[String: Any]],
      let message = choices.first?["message"] as? [String: Any],
      let content = message["content"] as? [[String: String]],
      let address = content.compactMap({ $0["image"] }).first, let url = URL(string: address),
      url.scheme == "https"
    else {
      throw Failure(reason: "百炼请求未成功（\(status)）" + (obj?["code"] as? String ?? "未收到图片地址"))
    }
    return url
  }
  static func fetch(_ prompt: String, key: String) async throws -> Data {
    let session = URLSession(configuration: .ephemeral)
    defer { session.finishTasksAndInvalidate() }
    let (body, response) = try await session.data(for: request(prompt: prompt, key: key))
    let url = try imageURL(body, status: (response as? HTTPURLResponse)?.statusCode ?? 0)
    let (image, res) = try await session.data(from: url)
    guard (res as? HTTPURLResponse)?.statusCode == 200 else {
      throw Failure(reason: "图片下载失败，生成请求可能已计费")
    }
    return image
  }
}
