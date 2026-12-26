package io.demo.istio.recommendation;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Map;
import java.util.function.Supplier;
import org.springframework.http.HttpStatus;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.server.ResponseStatusException;

@Component
public class MeshClient {
    // Separate application timeout; longer than the lab's Envoy timeout.
    private final RestClient client;

    public MeshClient() {
        var http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(1))
            .version(HttpClient.Version.HTTP_1_1).build();
        var factory = new JdkClientHttpRequestFactory(http);
        factory.setReadTimeout(Duration.ofSeconds(5));
        client = RestClient.builder().requestFactory(factory).build();
    }

    public Map<?, ?> get(String service, String path, Map<String, String> headers) {
        return invoke(service, () -> client.get().uri(url(service, path))
            .headers(h -> headers.forEach(h::set)).retrieve().body(Map.class));
    }

    public Map<?, ?> post(String service, String path, Object body) {
        return invoke(service, () -> client.post().uri(url(service, path))
            .body(body).retrieve().body(Map.class));
    }

    private String url(String service, String path) {
        return "http://" + service + ".istio-demo.svc.cluster.local:8080" + path;
    }

    private Map<?, ?> invoke(String service, Supplier<Map<?, ?>> call) {
        try {
            return call.get();
        } catch (RestClientResponseException e) {
            // Preserve downstream 503/504/403 etc. for visible lab outcomes.
            throw new ResponseStatusException(e.getStatusCode(), service + " returned " + e.getStatusCode().value());
        } catch (ResourceAccessException e) {
            throw new ResponseStatusException(HttpStatus.GATEWAY_TIMEOUT, service + " unavailable or timed out");
        }
    }
}
