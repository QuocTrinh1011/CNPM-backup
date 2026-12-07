package com.cnpm.clothingstore.catalog.controller;

import com.cnpm.clothingstore.service.CampaignProductPricing;
import com.cnpm.clothingstore.entity.Product;
import com.cnpm.clothingstore.repository.ProductRepository;
import com.cnpm.clothingstore.exception.ApiException;
import org.springframework.data.domain.*;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import java.math.BigDecimal;
import java.util.*;
import java.time.Instant;

@RestController
@RequestMapping("/api/products")
public class ProductController {
    private final ProductRepository products;
    private final CampaignProductPricing pricing;

    public ProductController(ProductRepository products, CampaignProductPricing pricing) {
        this.products = products;
        this.pricing = pricing;
    }

    @GetMapping
    public Page<ProductView> catalog(
            @RequestParam(defaultValue = "") String keyword,
            @RequestParam(defaultValue = "") String category,
            @RequestParam(defaultValue = "") String subCategory,
            @RequestParam(defaultValue = "NAM") String gender,
            @RequestParam(required = false) BigDecimal minPrice,
            @RequestParam(required = false) BigDecimal maxPrice,
            @RequestParam(defaultValue = "false") boolean onSale,
            @RequestParam(defaultValue = "newest") String sort,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "12") int size) {
        if (page < 0
                || size < 1
                || size > 48
                || minPrice != null && minPrice.signum() < 0
                || maxPrice != null && maxPrice.signum() < 0
                || (minPrice != null && maxPrice != null && minPrice.compareTo(maxPrice) > 0))
            throw new ApiException(
                    HttpStatus.BAD_REQUEST, "INVALID_FILTER", "Khoảng giá chưa hợp lệ.");
        String normalizedSubCategory = subCategory.trim().toUpperCase(Locale.ROOT);
        if (!Set.of("", "JEANS", "SHORT", "KAKI_CHINO", "JOGGER_LONG", "TROUSERS", "BOXER", "CARGO")
                .contains(normalizedSubCategory))
            throw new ApiException(
                    HttpStatus.BAD_REQUEST, "INVALID_FILTER", "Loại quần chưa hợp lệ.");
        Sort ordering =
                "oldest".equals(sort)
                        ? Sort.by("createdAt", "id").ascending()
                        : Sort.by("createdAt", "id").descending();
        var today = pricing.today();
        var pageOfProducts =
                products.searchCatalogFiltered(
                        keyword.trim(),
                        category.trim(),
                        normalizedSubCategory,
                        gender.trim(),
                        minPrice,
                        maxPrice,
                        onSale,
                        today,
                        sort,
                        PageRequest.of(page, size, ordering));
        if (pageOfProducts.isEmpty()) return pageOfProducts.map(product -> view(product, null));
        var offers = pricing.offersOn(today);
        return pageOfProducts.map(product -> view(product, offers.get(product.getId())));
    }

    @GetMapping("/categories")
    public List<String> categories() {
        return products.findActiveCategories();
    }

    @GetMapping("/{id}")
    public ProductView detail(@PathVariable Long id) {
        Product product =
                products.findByIdAndActiveTrue(id)
                        .orElseThrow(
                                () ->
                                        new ApiException(
                                                HttpStatus.NOT_FOUND,
                                                "PRODUCT_NOT_FOUND",
                                                "Không tìm thấy sản phẩm."));
        return view(product, pricing.currentOffers().get(id));
    }

    private ProductView view(Product product, CampaignProductPricing.Offer offer) {
        String badge = product.getBadge();
        if (offer == null && "ƯU ĐÃI".equalsIgnoreCase(badge)) badge = null;
        return new ProductView(
                product.getId(),
                product.getName(),
                product.getCategory(),
                product.getGender(),
                product.getDescription(),
                product.getMaterial(),
                product.getSizes(),
                product.getColors(),
                product.getPrice(),
                offer == null ? null : offer.salePrice(product.getPrice()),
                offer == null ? null : offer.remaining(),
                product.getStock(),
                product.getImageUrl(),
                product.getColorImages(),
                badge,
                product.isFeatured(),
                product.isActive(),
                product.getCreatedAt(),
                product.getUpdatedAt(),
                product.getSupplierId());
    }

    public record ProductView(
            Long id,
            String name,
            String category,
            String gender,
            String description,
            String material,
            String sizes,
            String colors,
            BigDecimal price,
            BigDecimal salePrice,
            Integer catalogSaleRemaining,
            int stock,
            String imageUrl,
            Map<String, List<String>> colorImages,
            String badge,
            boolean featured,
            boolean active,
            Instant createdAt,
            Instant updatedAt,
            Long supplierId) {}
}
