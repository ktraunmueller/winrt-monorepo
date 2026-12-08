import Dispatch
import Foundation
import WinAppSDK

extension Application {
    /// same as WinUI.Application.start, but with RunLoop and Dispatch support.
    /// - Parameter handler: initialize the Application in this handler
    /// - Parameter runLoop: this is called once the Application is initialized, and is responsible for running the RunLoop
    public static func startWithCustomRunLoop(_ runLoop: SwiftApplication.RunLoop,
        _ handler: @MainActor (ApplicationInitializationCallbackParams?) -> Void
    ) throws -> Int32 {
        try MainActor.assumeIsolated {
            // A DispatcherQueue must exist on the thread before initializing WindowsXamlManager
            // We create a dispatcherQueueController to create and manage the DispatcherQueue
            let dispatcherQueueController: DispatcherQueueController = try DispatcherQueueController.createOnCurrentThread()

            handler(nil)

            guard let application = Application.current else {
                fatalError("Application not created in callback")
            }

            let xamlManager: WindowsXamlManager = try WindowsXamlManager.initializeForCurrentThread()
            application.dispatcherShutdownMode = .onLastWindowClose

            let exitCode = try withExtendedLifetime([xamlManager, dispatcherQueueController, application]) {
                try runLoop(dispatcherQueueController.dispatcherQueue)
            }
            // Like Application.start, tear down XAML and the dispatcher queue on this thread. Otherwise, their
            // cleanup is left to DLL unload at process exit, which fails fast in CoreUIComponents.dll
            // once the text input framework has created a CoreUI context on this thread.
            try? xamlManager.close()
            try? dispatcherQueueController.shutdownQueue()
            return exitCode
        }
    }
}