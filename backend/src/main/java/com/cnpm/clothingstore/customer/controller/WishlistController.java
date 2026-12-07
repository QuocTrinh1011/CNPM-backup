package com.cnpm.clothingstore.customer.controller;

import com.cnpm.clothingstore.entity.*;
import com.cnpm.clothingstore.exception.ApiException;
import com.cnpm.clothingstore.repository.*;
import com.cnpm.clothingstore.auth.customer.service.AuthService;
import com.cnpm.clothingstore.service.CampaignProductPricing;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

@RestController
@RequestMapping("/api/wishlist")
public class WishlistController {
    private final AuthService auth;
    private final WishlistRepository wishlists;
    private final ProductRepository products;
    private final CampaignProductPricing pricing;

    public WishlistController(
            AuthService auth,
            WishlistRepository wishlists,
            ProductRepository products,
            CampaignProductPricing pricing) {
        this.auth = auth;
        this.wishlists = wishlists;
        this.products = products;
        this.pricing = pricing;
    }

    @GetMapping
    public List<WishlistView> list(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        var items =
                wishlists.findByCustomerIdOrderByCreatedAtDesc(
                        auth.requireCustomer(authorization).getId());
        if (items.isEmpty()) return List.of();
        var offers = pricing.currentOffers();
        return items.stream().map(item -> view(item, offers)).toList();
    }

    @PostMapping("/{productId}")
    public ResponseEntity<WishlistView> add(
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @PathVariable Long productId) {
        User customer = auth.requireCustomer(authorization);
        Product product =
                products.findByIdAndActiveTrue(productId)
                        .orElseThrow(
                                () ->
                                        new ApiException(
                                                HttpStatus.NOT_FOUND,
                                                "PRODUCT_NOT_FOUND",
                                                "Không tìm thấy sản phẩm."));
        WishlistItem item =
                wishlists
                        .findByCustomerIdAndProductId(customer.getId(), productId)
                        .orElseGet(
                                () -> {
                                    WishlistItem x = new WishlistItem();
                                    x.setCustomer(customer);
                                    x.setProduct(product);
                                    x.setCreatedAt(Instant.now());
                                    return x;
                                });
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(view(wishlists.save(item), pricing.currentOffers()));
    }

    @DeleteMapping("/{productId}")
    public ResponseEntity<Void> remove(
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @PathVariable Long productId) {
        wishlists
                .findByCustomerIdAndProductId(
                        auth.requireCustomer(authorization).getId(), productId)
                .ifPresent(wishlists::delete);
        return ResponseEntity.noContent().build();
    }

    private WishlistView view(WishlistItem item, Map<Long, CampaignProductPricing.Offer> offers) {
        Product p = item.getProduct();
        var offer = offers.get(p.getId());
        return new WishlistView(
                item.getId(),
                p.getId(),
                p.getName(),
                p.getImageUrl(),
                p.getPrice(),
                offer == null ? null : offer.salePrice(p.getPrice()),
                p.getCategory(),
                p.getStock(),
                p.getSizes(),
                p.getColors());
    }

    public record WishlistView(
            Long id,
            Long productId,
            String name,
            String imageUrl,
            BigDecimal price,
            BigDecimal salePrice,
            String category,
            int stock,
            String sizes,
            String colors) {}
}
