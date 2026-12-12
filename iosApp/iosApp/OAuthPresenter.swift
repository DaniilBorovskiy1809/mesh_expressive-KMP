import AuthenticationServices
import ComposeApp
import UIKit

private struct OAuthSessionRequest {
    let url: String
    let attemptId: String
    let completion: IOSOAuthCompletion
}

final class OAuthPresenter: NSObject, IOSOAuthPresenter {
    static let shared = OAuthPresenter()

    private var session: ASWebAuthenticationSession?
    private var presentationContext: AnyObject?
    private var attemptId: String?
    private var pendingRequest: OAuthSessionRequest?
    private var isCancellingSession = false

    func start(url: String, attemptId: String, completion: IOSOAuthCompletion) {
        DispatchQueue.main.async {
            let request = OAuthSessionRequest(url: url, attemptId: attemptId, completion: completion)
            if self.session != nil {
                self.pendingRequest?.completion.complete(redirectUrl: nil, errorMessage: "Вход отменён")
                self.pendingRequest = request
                self.cancelCurrentSession()
            } else {
                self.startSession(request)
            }
        }
    }

    func cancel(attemptId: String) {
        DispatchQueue.main.async {
            if self.pendingRequest?.attemptId == attemptId {
                let request = self.pendingRequest
                self.pendingRequest = nil
                request?.completion.complete(redirectUrl: nil, errorMessage: "Вход отменён")
            }
            guard self.attemptId == attemptId else { return }
            self.cancelCurrentSession()
        }
    }

    private func startSession(_ request: OAuthSessionRequest) {
        guard let components = URLComponents(string: request.url),
              components.scheme == "https",
              let host = components.host, !host.isEmpty,
              let loginURL = components.url,
              let redirect = components.queryItems?.first(where: {
                  $0.name == "redirect_uri" || $0.name == "redirect_url"
              })?.value,
              let callbackScheme = URLComponents(string: redirect)?.scheme?.lowercased(),
              ["dnevnik-mes", "diary-po", "dnevnik-myschool", "gosuslugi-school"].contains(callbackScheme) else {
            request.completion.complete(redirectUrl: nil, errorMessage: "Некорректная ссылка для входа")
            return
        }

        let window = activeWindow()
        guard let window else {
            request.completion.complete(redirectUrl: nil, errorMessage: "Не удалось найти активное окно приложения")
            return
        }

        let session = ASWebAuthenticationSession(url: loginURL, callbackURLScheme: callbackScheme) { [weak self] callback, error in
            let errorCode = (error as? ASWebAuthenticationSessionError)?.code
            DispatchQueue.main.async {
                guard let self, self.attemptId == request.attemptId else { return }
                self.clearSession()
                if let callback, callback.scheme?.lowercased() == callbackScheme {
                    request.completion.complete(redirectUrl: callback.absoluteString, errorMessage: nil)
                } else if errorCode == .canceledLogin {
                    request.completion.complete(redirectUrl: nil, errorMessage: "Вход отменён")
                } else {
                    request.completion.complete(redirectUrl: nil, errorMessage: "Не удалось завершить вход")
                }
                self.startPendingRequestIfNeeded()
            }
        }

        if #available(iOS 13.0, *) {
            let context = PresentationContext(window: window)
            session.presentationContextProvider = context
            self.presentationContext = context
        }
        self.session = session
        self.attemptId = request.attemptId
        guard session.start() else {
            clearSession()
            request.completion.complete(redirectUrl: nil, errorMessage: "Не удалось открыть системное окно входа. Попробуйте ещё раз.")
            startPendingRequestIfNeeded()
            return
        }
    }

    private func cancelCurrentSession() {
        guard !isCancellingSession, let session else { return }
        isCancellingSession = true
        session.cancel()
    }

    private func startPendingRequestIfNeeded() {
        guard session == nil, let request = pendingRequest else { return }
        pendingRequest = nil
        startSession(request)
    }

    private func clearSession() {
        attemptId = nil
        session = nil
        presentationContext = nil
        isCancellingSession = false
    }

    private func activeWindow() -> UIWindow? {
        if #available(iOS 13.0, *) {
            let activeWindows = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .filter { $0.activationState == .foregroundActive }
                .flatMap { $0.windows }
            if let window = activeWindows.first(where: {
                $0.isKeyWindow && !$0.isHidden && $0.alpha > 0 &&
                    $0.windowLevel == .normal && $0.rootViewController != nil
            }) ?? activeWindows.first(where: {
                !$0.isHidden && $0.alpha > 0 && $0.windowLevel == .normal &&
                    $0.rootViewController != nil
            }) {
                return window
            }
        }
        return UIApplication.shared.keyWindow
            ?? UIApplication.shared.windows.first(where: { $0.isKeyWindow })
    }
}

@available(iOS 13.0, *)
private final class PresentationContext: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let window: UIWindow

    init(window: UIWindow) {
        self.window = window
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        window
    }
}
