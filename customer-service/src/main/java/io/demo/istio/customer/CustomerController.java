package io.demo.istio.customer;

import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class CustomerController {
    record Customer(String id, String name, String city) {}
    private final Map<String, Customer> customers = Map.of(
        "c1", new Customer("c1", "Ananya", "Hyderabad"),
        "c2", new Customer("c2", "Ravi", "Bengaluru"));

    @GetMapping("/customers/{id}")
    public Customer find(@PathVariable String id) {
        var customer = customers.get(id);
        if (customer == null) throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Customer not found");
        return customer;
    }
}
