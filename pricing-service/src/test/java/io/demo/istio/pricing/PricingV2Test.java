package io.demo.istio.pricing;

import org.junit.jupiter.api.Test;
import java.math.BigDecimal;
import static org.junit.jupiter.api.Assertions.assertEquals;

class PricingV2Test {
    @Test void versionTwoDiscount() throws Exception {
        var price = new PricingController("v2").price("p1", 0);
        assertEquals("v2", price.version());
        assertEquals(new BigDecimal("900.00"), price.amount());
    }
}
