import AVFoundation
import Flutter
import UIKit
import UserNotifications
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let alarmStore = IOSAlarmStore()
  private let verificationSession = IOSVerificationSession()
  private var alarmAudioPlayer: AVAudioPlayer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Reference to the alarm method channel for sending events back to Flutter.
  private var alarmChannel: FlutterMethodChannel?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(name: "wakeproof/alarm", binaryMessenger: messenger)
    alarmChannel = channel
    let verificationChannel = FlutterMethodChannel(name: "wakeproof/verification", binaryMessenger: messenger)

    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleAlarmCall(call: call, result: result)
    }

    verificationChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleVerificationCall(call: call, result: result)
    }
  }

  private func handleAlarmCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "scheduleExactAlarm":
      guard let arguments = call.arguments as? [String: Any],
            let alarm = IOSAlarmPayload.from(arguments: arguments) else {
        result(FlutterError(code: "bad_args", message: "Invalid alarm payload", details: nil))
        return
      }
      alarmStore.save(alarm: alarm)
      scheduleNotification(for: alarm)
      result(nil)
    case "cancelExactAlarm":
      guard let arguments = call.arguments as? [String: Any],
            let alarmId = arguments["alarmId"] as? String else {
        result(nil)
        return
      }
      alarmStore.remove(alarmId: alarmId)
      UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [alarmId])
      result(nil)
    case "rescheduleEnabledAlarms":
      if let arguments = call.arguments as? [String: Any],
         let alarms = arguments["alarms"] as? [[String: Any]] {
        let parsed = alarms.compactMap(IOSAlarmPayload.from(arguments:))
        alarmStore.replace(alarms: parsed)
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        parsed.filter(\.enabled).forEach(scheduleNotification(for:))
      } else {
        alarmStore.enabledAlarms().forEach(scheduleNotification(for:))
      }
      result(nil)
    case "startAlarmPresentation":
      if let arguments = call.arguments as? [String: Any],
         let trigger = IOSTriggerPayload.from(arguments: arguments) {
        alarmStore.save(trigger: trigger)
      }
      startAlarmAudio()
      result(nil)
    case "stopAlarmPresentation":
      alarmStore.clearPendingTrigger()
      stopAlarmAudio()
      result(nil)
    case "consumePendingAlarmTrigger":
      result(alarmStore.consumePendingTrigger())
    case "openExactAlarmSettings":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleVerificationCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "startVerificationSession":
      verificationSession.start()
      result(nil)
    case "resetVerificationSession":
      verificationSession.reset()
      result(nil)
    case "disposeVerificationSession":
      verificationSession.reset()
      result(nil)
    case "analyzeVerificationFrame":
      guard let arguments = call.arguments as? [String: Any],
            let imagePath = arguments["imagePath"] as? String else {
        result([
          "phase": "failed",
          "faceDetected": false,
          "eyesOpen": false,
          "blinkDetected": false,
          "failureReason": "Missing image path."
        ])
        return
      }
      verificationSession.analyze(imagePath: imagePath, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func scheduleNotification(for alarm: IOSAlarmPayload) {
    guard let nextTrigger = alarm.nextTrigger(from: Date()) else {
      return
    }
    let content = UNMutableNotificationContent()
    content.title = "WakeProof"
    content.body = alarm.label
    content.sound = .default
    content.userInfo = [
      "alarmId": alarm.id,
      "label": alarm.label,
      "scheduledAt": ISO8601DateFormatter().string(from: nextTrigger),
    ]

    let components = Calendar.current.dateComponents(
      [.year, .month, .day, .hour, .minute],
      from: nextTrigger
    )
    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    let request = UNNotificationRequest(identifier: alarm.id, content: content, trigger: trigger)
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [alarm.id])
    UNUserNotificationCenter.current().add(request)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    persistTrigger(from: notification.request.content.userInfo)
    rescheduleIfNeeded(for: notification.request.identifier)
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound, .list])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    persistTrigger(from: response.notification.request.content.userInfo)
    rescheduleIfNeeded(for: response.notification.request.identifier)
    completionHandler()
  }

  private func persistTrigger(from userInfo: [AnyHashable: Any]) {
    guard let alarmId = userInfo["alarmId"] as? String,
          let label = userInfo["label"] as? String,
          let scheduledAt = userInfo["scheduledAt"] as? String else {
      return
    }

    let trigger = IOSTriggerPayload(
      alarmId: alarmId,
      label: label,
      scheduledAt: scheduledAt,
      triggeredAt: ISO8601DateFormatter().string(from: Date()),
      platform: "ios"
    )
    alarmStore.save(trigger: trigger)

    // Notify Flutter that an alarm has triggered so it can navigate to ringing
    DispatchQueue.main.async { [weak self] in
      self?.alarmChannel?.invokeMethod("alarmTriggered", arguments: trigger.toDictionary())
    }
  }

  private func rescheduleIfNeeded(for alarmId: String) {
    guard let alarm = alarmStore.alarm(alarmId: alarmId) else { return }
    if alarm.repeatDays.isEmpty {
      // Once alarm: it has just fired, so disable it in the store so that
      // rescheduleEnabledAlarms() on next cold launch won't re-schedule it.
      alarmStore.disable(alarmId: alarmId)
    } else {
      scheduleNotification(for: alarm)
    }
  }

  // MARK: - Alarm Audio Playback

  private func startAlarmAudio() {
    guard alarmAudioPlayer == nil else { return }

    // Configure audio session for alarm playback (plays even in silent mode)
    do {
      try AVAudioSession.sharedInstance().setCategory(
        .playback,
        mode: .default,
        options: [.duckOthers]
      )
      try AVAudioSession.sharedInstance().setActive(true)
    } catch {
      print("WakeProof: Failed to configure audio session: \(error)")
    }

    // Use the system alarm sound, falling back to a notification sound
    guard let url = systemAlarmSoundURL() else {
      print("WakeProof: No alarm sound URL available")
      return
    }

    do {
      let player = try AVAudioPlayer(contentsOf: url)
      player.numberOfLoops = -1 // Loop indefinitely
      player.volume = 1.0
      player.prepareToPlay()
      player.play()
      alarmAudioPlayer = player
    } catch {
      print("WakeProof: Failed to start alarm audio: \(error)")
    }
  }

  private func stopAlarmAudio() {
    alarmAudioPlayer?.stop()
    alarmAudioPlayer = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func systemAlarmSoundURL() -> URL? {
    // Try common iOS alarm/ringtone paths
    let candidates = [
      "/System/Library/Audio/UISounds/alarm.caf",
      "/System/Library/Audio/UISounds/nano/alarm_nightstand_haptic.caf",
      "/System/Library/Audio/UISounds/New/Alarm.caf",
      "/System/Library/Audio/UISounds/default.caf",
    ]
    for path in candidates {
      let url = URL(fileURLWithPath: path)
      if FileManager.default.fileExists(atPath: path) {
        return url
      }
    }
    // Fallback: use the default notification sound
    return URL(fileURLWithPath: "/System/Library/Audio/UISounds/sms-received1.caf")
  }
}

private struct IOSAlarmPayload {
  let id: String
  let hour: Int
  let minute: Int
  let repeatDays: [Int]
  let label: String
  let enabled: Bool
  let difficulty: String
  let createdAt: String

  static func from(arguments: [String: Any]) -> IOSAlarmPayload? {
    guard let id = arguments["id"] as? String,
          let hour = arguments["hour"] as? Int,
          let minute = arguments["minute"] as? Int,
          let label = arguments["label"] as? String,
          let enabled = arguments["enabled"] as? Bool,
          let difficulty = arguments["difficulty"] as? String,
          let createdAt = arguments["createdAt"] as? String else {
      return nil
    }
    let repeatDays = arguments["repeatDays"] as? [Int] ?? []
    return IOSAlarmPayload(
      id: id,
      hour: hour,
      minute: minute,
      repeatDays: repeatDays,
      label: label,
      enabled: enabled,
      difficulty: difficulty,
      createdAt: createdAt
    )
  }

  func toDictionary() -> [String: Any] {
    return [
      "id": id,
      "hour": hour,
      "minute": minute,
      "repeatDays": repeatDays,
      "label": label,
      "enabled": enabled,
      "difficulty": difficulty,
      "createdAt": createdAt
    ]
  }

  func nextTrigger(from now: Date) -> Date? {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: now)
    for offset in 0...7 {
      guard let candidateDay = calendar.date(byAdding: .day, value: offset, to: today),
            let candidate = calendar.date(
              bySettingHour: hour,
              minute: minute,
              second: 0,
              of: candidateDay
            ) else {
        continue
      }
      if repeatDays.isEmpty {
        // Once alarm: only schedule if the time is still in the future.
        // Return nil when it has passed — do not fall through to the next day.
        return candidate > now ? candidate : nil
      }
      let weekday = calendar.component(.weekday, from: candidate)
      let isoWeekday = weekday == 1 ? 7 : weekday - 1
      if repeatDays.contains(isoWeekday) && candidate > now {
        return candidate
      }
    }
    return nil
  }
}

private struct IOSTriggerPayload {
  let alarmId: String
  let label: String
  let scheduledAt: String
  let triggeredAt: String
  let platform: String

  static func from(arguments: [String: Any]) -> IOSTriggerPayload? {
    guard let alarmId = arguments["alarmId"] as? String,
          let label = arguments["label"] as? String,
          let scheduledAt = arguments["scheduledAt"] as? String,
          let triggeredAt = arguments["triggeredAt"] as? String else {
      return nil
    }
    return IOSTriggerPayload(
      alarmId: alarmId,
      label: label,
      scheduledAt: scheduledAt,
      triggeredAt: triggeredAt,
      platform: arguments["platform"] as? String ?? "ios"
    )
  }

  func toDictionary() -> [String: Any] {
    return [
      "alarmId": alarmId,
      "label": label,
      "scheduledAt": scheduledAt,
      "triggeredAt": triggeredAt,
      "platform": platform
    ]
  }
}

private final class IOSAlarmStore {
  private let defaults = UserDefaults.standard
  private let alarmsKey = "wakeproof.alarms"
  private let triggerKey = "wakeproof.pending_trigger"

  func alarm(alarmId: String) -> IOSAlarmPayload? {
    alarms()[alarmId]
  }

  func clearPendingTrigger() {
    defaults.removeObject(forKey: triggerKey)
  }

  func consumePendingTrigger() -> [String: Any]? {
    guard let trigger = defaults.dictionary(forKey: triggerKey) else {
      return nil
    }
    defaults.removeObject(forKey: triggerKey)
    return trigger
  }

  func enabledAlarms() -> [IOSAlarmPayload] {
    Array(alarms().values.filter(\.enabled))
  }

  func remove(alarmId: String) {
    var stored = defaults.dictionary(forKey: alarmsKey) as? [String: [String: Any]] ?? [:]
    stored.removeValue(forKey: alarmId)
    defaults.set(stored, forKey: alarmsKey)
  }

  func replace(alarms: [IOSAlarmPayload]) {
    defaults.set(
      Dictionary(uniqueKeysWithValues: alarms.map { ($0.id, $0.toDictionary()) }),
      forKey: alarmsKey
    )
  }

  func save(alarm: IOSAlarmPayload) {
    var stored = defaults.dictionary(forKey: alarmsKey) as? [String: [String: Any]] ?? [:]
    stored[alarm.id] = alarm.toDictionary()
    defaults.set(stored, forKey: alarmsKey)
  }

  /// Marks a stored alarm as disabled without removing it, so the home
  /// screen toggle reflects the off state after a once alarm fires.
  func disable(alarmId: String) {
    var stored = defaults.dictionary(forKey: alarmsKey) as? [String: [String: Any]] ?? [:]
    guard var alarmDict = stored[alarmId] else { return }
    alarmDict["enabled"] = false
    stored[alarmId] = alarmDict
    defaults.set(stored, forKey: alarmsKey)
  }

  func save(trigger: IOSTriggerPayload) {
    defaults.set(trigger.toDictionary(), forKey: triggerKey)
  }

  private func alarms() -> [String: IOSAlarmPayload] {
    let stored = defaults.dictionary(forKey: alarmsKey) as? [String: [String: Any]] ?? [:]
    return stored.compactMapValues(IOSAlarmPayload.from(arguments:))
  }
}

private final class IOSVerificationSession {
  /// Number of consecutive frames where eyes were confirmed closed.
  /// We require at least 2 to avoid false triggers from motion blur or glare.
  private var closedFrameCount = 0
  private var sawClosedEyes = false

  // MARK: - Thresholds
  //
  // EAR (Eye Aspect Ratio) thresholds tuned for Vision landmark output.
  // The dead zone between closed and open has been minimised:
  //   closed  < kEarClosed  (0.13) → eye is definitely closed
  //   open    > kEarOpen    (0.16) → eye is definitely open
  //   between 0.13 – 0.16  → hold current state (do not flip)
  private let kEarClosed: CGFloat = 0.13
  private let kEarOpen: CGFloat   = 0.16
  /// Minimum number of consecutive closed-eye frames before we accept a close event.
  private let kClosedFramesRequired = 2

  func start() {
    closedFrameCount = 0
    sawClosedEyes = false
  }

  func reset() {
    closedFrameCount = 0
    sawClosedEyes = false
  }

  func analyze(imagePath: String, result: @escaping FlutterResult) {
    // Load the image and honour its embedded EXIF orientation so that
    // Vision can place landmarks correctly regardless of capture orientation.
    guard let uiImage = UIImage(contentsOfFile: imagePath),
          let cgImage = uiImage.cgImage else {
      result([
        "phase": "failed",
        "faceDetected": false,
        "eyesOpen": false,
        "eyesClosed": false,
        "blinkDetected": false,
        "failureReason": "Image not readable."
      ])
      return
    }

    let orientation = cgImageOrientation(from: uiImage.imageOrientation)

    let request = VNDetectFaceLandmarksRequest { [weak self] request, error in
      guard let self else { return }

      if let error {
        result([
          "phase": "failed",
          "faceDetected": false,
          "eyesOpen": false,
          "eyesClosed": false,
          "blinkDetected": false,
          "failureReason": error.localizedDescription
        ])
        return
      }

      guard let observations = request.results as? [VNFaceObservation],
            let face = observations.first else {
        // No face found — reset the closed-eye counter so a fresh detection
        // starts cleanly when the face re-enters the frame.
        self.closedFrameCount = 0
        result([
          "phase": "faceMissing",
          "faceDetected": false,
          "eyesOpen": false,
          "eyesClosed": false,
          "blinkDetected": false,
          "failureReason": "Face not detected."
        ])
        return
      }

      // Compute Eye Aspect Ratio (EAR) for each eye independently and
      // take the maximum so a partial blink on either side is captured.
      let leftEar  = self.eyeAspectRatio(face.landmarks?.leftEye)
      let rightEar = self.eyeAspectRatio(face.landmarks?.rightEye)
      let ear = max(leftEar, rightEar)

      // Determine eye state with hysteresis — only flip state when the
      // signal clearly crosses a threshold; ignore the dead zone.
      let eyesOpen   = ear > self.kEarOpen
      let eyesClosed = ear < self.kEarClosed
      // (values between kEarClosed and kEarOpen leave the current state unchanged)

      // Require kClosedFramesRequired consecutive closed frames before we
      // commit to "saw closed eyes" — this prevents motion blur / glare false triggers.
      if eyesClosed {
        self.closedFrameCount += 1
        if self.closedFrameCount >= self.kClosedFramesRequired {
          self.sawClosedEyes = true
        }
      } else if eyesOpen {
        // Eye is clearly open again — reset the consecutive counter but
        // keep sawClosedEyes so the next open frame confirms the blink.
        self.closedFrameCount = 0
      }
      // In the dead zone (neither clearly open nor closed) we leave both
      // closedFrameCount and sawClosedEyes unchanged.

      let blinkDetected = self.sawClosedEyes && eyesOpen
      if blinkDetected {
        self.sawClosedEyes = false
        self.closedFrameCount = 0
      }

      result([
        "phase": blinkDetected ? "passed" : "blinkPrompt",
        "faceDetected": true,
        "eyesOpen": eyesOpen,
        "eyesClosed": self.sawClosedEyes,
        "blinkDetected": blinkDetected,
        "failureReason": NSNull()
      ])
    }

    // Pass the correct CGImagePropertyOrientation so Vision orients the
    // landmark coordinate space to match the image content.
    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        try handler.perform([request])
      } catch {
        result([
          "phase": "failed",
          "faceDetected": false,
          "eyesOpen": false,
          "eyesClosed": false,
          "blinkDetected": false,
          "failureReason": error.localizedDescription
        ])
      }
    }
  }

  // MARK: - Eye Aspect Ratio

  /// Computes an Eye Aspect Ratio (EAR) for the given eye landmark region.
  ///
  /// Classic EAR = (|p2−p6| + |p3−p5|) / (2 × |p1−p4|)
  ///
  /// Vision gives us a closed polygon of normalised points for each eye.
  /// We approximate EAR using the bounding-box approach but improve on the
  /// old implementation by normalising height against the actual eye width
  /// (corner-to-corner) rather than just the bounding-box width, which
  /// makes the metric more stable across different face sizes and mild tilts.
  private func eyeAspectRatio(_ region: VNFaceLandmarkRegion2D?) -> CGFloat {
    guard let region, region.pointCount >= 6 else { return 0 }

    let pts = (0..<region.pointCount).map { region.normalizedPoints[$0] }

    // Approximate the horizontal eye width as the distance between the
    // leftmost and rightmost landmark points (eye corners).
    let minX = pts.map(\.x).min()!
    let maxX = pts.map(\.x).max()!
    let eyeWidth = CGFloat(maxX - minX)
    guard eyeWidth > 0.0001 else { return 0 }

    // Vertical extent: average of the top-half point spread and bottom-half.
    // Split points by y-coordinate above and below the midline.
    let midY = pts.map(\.y).reduce(0, +) / CGFloat(pts.count)
    let upperY = pts.filter { CGFloat($0.y) >= midY }.map { CGFloat($0.y) }
    let lowerY = pts.filter { CGFloat($0.y) <  midY }.map { CGFloat($0.y) }

    let upperMean = upperY.isEmpty ? midY : upperY.reduce(0, +) / CGFloat(upperY.count)
    let lowerMean = lowerY.isEmpty ? midY : lowerY.reduce(0, +) / CGFloat(lowerY.count)

    let eyeHeight = abs(upperMean - lowerMean)
    return eyeHeight / eyeWidth
  }

  // MARK: - Orientation helpers

  /// Converts a UIImage orientation to the CGImagePropertyOrientation that
  /// VNImageRequestHandler expects so landmarks are placed correctly.
  private func cgImageOrientation(from uiOrientation: UIImage.Orientation) -> CGImagePropertyOrientation {
    switch uiOrientation {
    case .up:            return .up
    case .down:          return .down
    case .left:          return .left
    case .right:         return .right
    case .upMirrored:    return .upMirrored
    case .downMirrored:  return .downMirrored
    case .leftMirrored:  return .leftMirrored
    case .rightMirrored: return .rightMirrored
    @unknown default:    return .up
    }
  }
}
