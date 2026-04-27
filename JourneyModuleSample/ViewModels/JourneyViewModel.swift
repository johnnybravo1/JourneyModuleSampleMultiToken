import Foundation
import PingOidc
import PingOrchestrate
import PingLogger
import PingStorage
import PingJourney
import Combine

// MARK: - Reusable Request Interceptor Module

nonisolated final class RequestInterceptorConfig: @unchecked Sendable {
    var headers: [String: String] = [:]
    var parameters: [String: String] = [:]
    
    @discardableResult
    func header(name: String, value: String) -> RequestInterceptorConfig {
        headers[name] = value
        return self
    }
    
    @discardableResult
    func parameter(name: String, value: String) -> RequestInterceptorConfig {
        parameters[name] = value
        return self
    }
}

//final class RequestInterceptor {
//    nonisolated static let config: Module<RequestInterceptorConfig> = Module.of({ RequestInterceptorConfig() }) { setup in
//        let config = setup.config
//        
//        setup.start { context, request in
//            var req = request
//            
//            for (name, value) in config.headers {
//                req.setHeader(name: name, value: value)
//            }
//            
//            for (name, value) in config.parameters {
//                req.setParameter(name: name, value: value)
//            }
//            
//            return req
//        }
//        
//        setup.next { context, node, request in
//            var req = request
//            
//            for (name, value) in config.headers {
//                req.setHeader(name: name, value: value)
//            }
//            
//            for (name, value) in config.parameters {
//                req.setParameter(name: name, value: value)
//            }
//            
//            return req
//        }
//    }
//}





// MARK: - JourneyViewModel

@MainActor
class JourneyViewModel: ObservableObject {
    
    nonisolated private static let serverUrl = "https://forgerock.retaildevikscluster-46e544cd60b778e71a17cbb7b32c6e71-0000.eu-gb.containers.appdomain.cloud/am"
    nonisolated private static let realm = "sme"
    nonisolated private static let discovery = "\(serverUrl)/oauth2/realms/root/realms/\(realm)/.well-known/openid-configuration"

    static let journey = Journey.createJourney { config in
        config.serverUrl = JourneyViewModel.serverUrl
        config.logger = LogManager.standard
        config.realm = JourneyViewModel.realm
        config.cookie = "iPlanetDirectoryPro"
        config.module(PingJourney.OidcModule.config) { oidcValue in
            oidcValue.clientId = "bacb-mobile-app-dev"
            oidcValue.scopes = [ "profile"]
            //oidcValue.redirectUri = "com.example.demo://oauth2redirect"
            oidcValue.redirectUri = "https://forgerock.74.retail.digitaliks/register"
            oidcValue.discoveryEndpoint = JourneyViewModel.discovery
            oidcValue.storage = KeychainStorage<Token>(account: "standard_session_tokens")
        }
    }
    
//    nonisolated private static let serverUrl = "https://ciam74.apis.co-operativebanktest.co.uk/am"
//    nonisolated private static let realm = "sme"
//    nonisolated private static let discovery = "\(serverUrl)/oauth2/realms/root/realms/\(realm)/.well-known/openid-configuration"
//
//    static let journey = Journey.createJourney { config in
//        config.serverUrl = JourneyViewModel.serverUrl
//        config.logger = LogManager.standard
//        config.realm = JourneyViewModel.realm
//        config.cookie = "iPlanetDirectoryPro"
//        config.module(PingJourney.OidcModule.config) { oidcValue in
//            oidcValue.clientId = "bacb-mobileapp-uat"
//            oidcValue.scopes = [ "profile"]
//            //oidcValue.redirectUri = "com.example.demo://oauth2redirect"
//            oidcValue.redirectUri = "https://forgerock.74.retail.digitaliks/enduser"
//            oidcValue.discoveryEndpoint = JourneyViewModel.discovery
//            oidcValue.storage = KeychainStorage<Token>(account: "standard_session_tokens")
//        }
//    }

    static let stepUpJourney = Journey.createJourney { config in
        config.serverUrl = JourneyViewModel.serverUrl
        config.realm = JourneyViewModel.realm
        config.cookie = "iPlanetDirectoryPro"

        config.module(PingJourney.OidcModule.config) { oidcValue in
            oidcValue.clientId = "bacb-mobile-app-dev1"
            oidcValue.scopes = ["profile"]
            oidcValue.redirectUri = "https://forgerock.74.retail.digitaliks/register"
            oidcValue.discoveryEndpoint = JourneyViewModel.discovery
            oidcValue.storage = KeychainStorage<Token>(account: "stepup_session_tokens")
        }

//        config.module(RequestInterceptor.config) { interceptorConfig in
//            if let token = JourneyViewModel.getStandardTokenSync() {
//                interceptorConfig.parameter(name: "access_token", value: token)
//            }
//        }
    }

    @Published public var state: JourneyState = JourneyState()
    @Published public var isLoading: Bool = false
    @Published public var showJourneyNameInput: Bool = true

    init() {}

    nonisolated private static func getStandardTokenSync() -> String? {
        // A simple thread-safe container to hold the result
        final class TokenContainer: @unchecked Sendable {
            var value: String?
        }
        
        let container = TokenContainer()
        let semaphore = DispatchSemaphore(value: 0)
        
        Task.detached { @Sendable in
            let storage = KeychainStorage<Token>(account: "standard_session_tokens")
            if let token = try? await storage.get() {
                container.value = token.accessToken
            }
            semaphore.signal()
        }
        
        _ = semaphore.wait(timeout: .now() + 1.5)
        return container.value
    }




    public func startJourney(with journeyName: String) async {
        isLoading = true
        let next = await JourneyViewModel.journey.start(journeyName) { options in
            options.forceAuth = true
        }
        self.state = JourneyState(node: next)
        self.showJourneyNameInput = false
        self.isLoading = false
    }

    public func startStepUp(with journeyName: String) async {
        isLoading = true
        let next = await JourneyViewModel.stepUpJourney.start(journeyName) { options in
            options.forceAuth = true
            options.noSession = true
        }
        self.state = JourneyState(node: next)
        self.showJourneyNameInput = false
        self.isLoading = false
    }

    public func next(node: Node) async {
        isLoading = true
        if let current = node as? ContinueNode {
            let next = await current.next()
            self.state = JourneyState(node: next)
            isLoading = false
        }
    }
    
    public func reset() {
        showJourneyNameInput = true
        state = JourneyState()
        isLoading = false
    }

    func getSavedJourneyName() -> String { UserDefaults.standard.string(forKey: "journeyName") ?? "" }
    func saveJourneyName(_ journeyName: String) { UserDefaults.standard.set(journeyName, forKey: "journeyName") }
}

class JourneyState {
    var node: Node? = nil
    init(node: Node? = nil) { self.node = node }
}
