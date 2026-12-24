import Testing
import WakeDashCore
import WakeDashTestSupport
@testable import OnboardingFeature

@MainActor
struct OnboardingViewModelTests {
    private func makeModel(_ env: TestEnvironment) -> OnboardingViewModel {
        OnboardingViewModel(engine: env.engine, preferences: env.preferences)
    }

    @Test
    func theRightAnswerRaisesTheSun() {
        let model = makeModel(TestEnvironment())
        #expect(model.choices.contains(model.demo.answer))
        let before = model.sunrise
        model.answer(10)
        #expect(model.step == .tryIt)
        #expect(model.wrongTick == 1)
        model.answer(model.demo.answer)
        #expect(model.step == .solved)
        #expect(model.sunrise > before)
    }

    @Test
    func permissionIsRequestedOnlyWhenAnAlarmIsSet() async {
        let env = TestEnvironment(permission: .notDetermined)
        let model = makeModel(env)
        model.answer(12)
        model.chooseTime()
        #expect(env.system.permission == .notDetermined)
        await model.setAlarm()
        #expect(env.system.permission == .authorized)
        #expect(env.system.ids(of: .main).count == 1)
        #expect(env.engine.alarms.first?.weekdays == [2, 3, 4, 5, 6])
        #expect(env.preferences.hasOnboarded)
    }

    @Test
    func refusingPermissionStillKeepsTheAlarm() async {
        let env = TestEnvironment(permission: .notDetermined)
        env.system.permissionAfterPrompt = .denied
        await makeModel(env).setAlarm()
        #expect(env.engine.alarms.count == 1)
        #expect(env.engine.unscheduled.count == 1)
        #expect(env.preferences.hasOnboarded)
    }

    @Test
    func skippingCreatesNothing() {
        let env = TestEnvironment(permission: .notDetermined)
        makeModel(env).skip()
        #expect(env.preferences.hasOnboarded)
        #expect(env.engine.alarms.isEmpty)
        #expect(env.system.permission == .notDetermined)
    }
}
