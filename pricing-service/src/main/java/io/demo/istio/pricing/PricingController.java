package io.demo.istio.pricing;

import java.math.BigDecimal;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class PricingController {
    record Price(String productId, BigDecimal amount, String currency, String version, int attempt) {}
    private final String version;
    private final Map<String, AtomicInteger> attempts = new ConcurrentHashMap<>();

    public PricingController(@Value("${demo.version}") String version) { this.version = version; }

    @GetMapping("/prices/{id}")
    public Price price(@PathVariable String id, @RequestParam(defaultValue = "0") long delayMs)
            throws InterruptedException {
        if (delayMs < 0 || delayMs > 2500) throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "delayMs must be 0-2500");
        if (delayMs > 0) Thread.sleep(delayMs); // demo-only: deliberately slow endpoint
        return quote(id, 1);
    }

    // The first request for a new demo ID fails. A proxy retry with that ID succeeds.
    @GetMapping("/prices/{id}/flaky")
    public Price flaky(@PathVariable String id, @RequestHeader("x-demo-id") String key) {
        int attempt = attempts.computeIfAbsent(key, k -> new AtomicInteger()).incrementAndGet();
        if (attempt == 1) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Simulated transient error");
        return quote(id, attempt);
    }

    private Price quote(String id, int attempt) {
        BigDecimal base = switch (id) {
            case "p1" -> new BigDecimal("1000.00");
            case "p2" -> new BigDecimal("1500.00");
            default -> throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Product not found");
        };
        // Genuine behavior difference between deployments of the same service.
        BigDecimal price = version.equals("v2") ? base.multiply(new BigDecimal("0.90")) : base;
        return new Price(id, price.setScale(2), "INR", version, attempt);
    }
}
