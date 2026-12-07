package com.cnpm.clothingstore.service;

import com.cnpm.clothingstore.repository.PromotionProductRuleRepository;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Map;
import java.util.stream.Collectors;

@Service
public class CampaignProductPricing {
    private final PromotionProductRuleRepository rules;

    public CampaignProductPricing(PromotionProductRuleRepository rules) {
        this.rules = rules;
    }

    public LocalDate today() {
        return LocalDate.now(ZoneId.of("Asia/Ho_Chi_Minh"));
    }

    public Map<Long, Offer> currentOffers() {
        return offersOn(today());
    }

    public Map<Long, Offer> offersOn(LocalDate day) {
        return rules.findCurrentOffers(day).stream()
                .collect(
                        Collectors.toMap(
                                PromotionProductRuleRepository.CurrentCampaignProductOffer
                                        ::getProductId,
                                rule ->
                                        new Offer(
                                                rule.getDiscountPercent(),
                                                rule.getQuantityLimit() == null
                                                        ? null
                                                        : rule.getQuantityLimit()
                                                                - rule.getUsedQuantity())));
    }

    public static BigDecimal discount(BigDecimal price, int quantity, BigDecimal percent) {
        return price.multiply(BigDecimal.valueOf(quantity))
                .multiply(percent)
                .movePointLeft(2)
                .setScale(2, RoundingMode.HALF_UP);
    }

    public record Offer(BigDecimal percent, Integer remaining) {
        public BigDecimal salePrice(BigDecimal price) {
            return price.subtract(discount(price, 1, percent));
        }
    }
}
