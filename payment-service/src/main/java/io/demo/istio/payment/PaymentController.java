package io.demo.istio.payment;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class PaymentController {
    record PaymentRequest(String orderId, boolean decline) {}
    record Payment(String orderId, String status) {}

    @PostMapping("/payments")
    public Payment pay(@RequestBody PaymentRequest request) {
        if (request.orderId() == null || request.orderId().isBlank())
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "orderId required");
        // No payment details, payment gateway or real financial transaction.
        return new Payment(request.orderId(), request.decline() ? "DECLINED" : "APPROVED");
    }
}
