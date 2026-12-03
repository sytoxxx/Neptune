import SwiftUI
import CoreMotion
import WatchKit

@MainActor final class PrivacyController: ObservableObject {
    @Published var hidden=false
    private let motion=CMMotionManager()
    private var detector=GestureDetector()
    private var timer:Timer?
    private var lastInteraction=Date()
    private var settings=PrivacySettings()
    func start(_ settings:PrivacySettings) {
        stop();self.settings=settings;detector=GestureDetector();lastInteraction=Date()
        if !hidden && motion.isDeviceMotionAvailable && (settings.shake || settings.rotation) {
            motion.deviceMotionUpdateInterval=0.1
            motion.startDeviceMotionUpdates(to:.main) { [weak self] data,_ in
                // Core Motion delivers this handler on the main operation queue above.
                MainActor.assumeIsolated {
                    guard let self, let sample = data, !self.hidden else { return }
                    let a = sample.userAcceleration, r = sample.rotationRate, g = sample.gravity
                    if self.detector.sample(time: sample.timestamp, acceleration: sqrt(a.x*a.x+a.y*a.y+a.z*a.z),
                                            speed: sqrt(r.x*r.x+r.y*r.y+r.z*r.z), gravity: [g.x,g.y,g.z],
                                            settings: self.settings) { self.hide() }
                }
            }
        }
        if !hidden && settings.inactivity>0 {timer=Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in Task { @MainActor in guard let self else{return};if Date().timeIntervalSince(self.lastInteraction)>=Double(self.settings.inactivity){self.hide()} } }}
    }
    func touch(){lastInteraction=Date()}
    func hide(){guard !hidden else{return};hidden=true;stop();if settings.haptics {WKInterfaceDevice.current().play(.click)}}
    func restore(_ settings:PrivacySettings){hidden=false;start(settings)}
    func stop(){motion.stopDeviceMotionUpdates();timer?.invalidate();timer=nil}
}
