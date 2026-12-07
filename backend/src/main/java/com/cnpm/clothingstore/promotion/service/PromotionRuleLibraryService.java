package com.cnpm.clothingstore.promotion.service;

import com.cnpm.clothingstore.service.*;

import com.cnpm.clothingstore.entity.PromotionInvoicePreset;
import com.cnpm.clothingstore.entity.PromotionProductPreset;
import com.cnpm.clothingstore.exception.ApiException;
import com.cnpm.clothingstore.repository.ProductRepository;
import com.cnpm.clothingstore.repository.PromotionInvoicePresetRepository;
import com.cnpm.clothingstore.repository.PromotionProductRuleRepository;
import com.cnpm.clothingstore.repository.PromotionProductPresetRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;

@Service
public class PromotionRuleLibraryService {
    private static final ZoneId STORE_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final BigDecimal MAX_PERCENT = new BigDecimal("100.00");
    private static final BigDecimal MAX_INVOICE_AMOUNT = new BigDecimal("9999999999999.99");

    private final PromotionInvoicePresetRepository invoicePresets;
    private final PromotionProductPresetRepository productPresets;
    private final ProductRepository products;
    private final PromotionProductRuleRepository productRules;

    public PromotionRuleLibraryService(
            PromotionInvoicePresetRepository invoicePresets,
            PromotionProductPresetRepository productPresets,
            ProductRepository products,
            PromotionProductRuleRepository productRules) {
        this.invoicePresets = invoicePresets;
        this.productPresets = productPresets;
        this.products = products;
        this.productRules = productRules;
    }

    @Transactional(readOnly = true)
    public LibraryView list() {
        return new LibraryView(
                invoicePresets.findAllByOrderByMinimumInvoiceAmountAscIdAsc().stream()
                        .map(this::toView)
                        .toList(),
                productPresets.findAllByOrderByIdDesc().stream().map(this::toView).toList(),
                products.findCurrentSaleProducts().stream()
                        .map(
                                product ->
                                        new CatalogSaleProductView(
                                                product.getProductId(),
                                                product.getProductName(),
                                                product.getRegularPrice(),
                                                product.getSalePrice(),
                                                product.getQuantityLimit(),
                                                product.getUsedQuantity()))
                        .toList(),
                productRules.findCurrentOffers(LocalDate.now(STORE_ZONE)).stream()
                        .map(this::toCampaignOfferView)
                        .toList());
    }

    private CampaignProductOfferView toCampaignOfferView(
            PromotionProductRuleRepository.CurrentCampaignProductOffer offer) {
        BigDecimal price = offer.getRegularPrice();
        BigDecimal percent = offer.getDiscountPercent();
        BigDecimal salePrice = price.subtract(CampaignProductPricing.discount(price, 1, percent));
        return new CampaignProductOfferView(
                offer.getRuleId(),
                offer.getProductId(),
                offer.getProductName(),
                price,
                salePrice,
                percent,
                offer.getQuantityLimit(),
                offer.getUsedQuantity(),
                offer.getCampaignCode(),
                offer.getCampaignName(),
                offer.getCampaignStartDate(),
                offer.getCampaignEndDate());
    }

    @Transactional
    public InvoicePresetView createInvoicePreset(InvoicePresetInput input) {
        PromotionInvoicePreset entity = new PromotionInvoicePreset();
        applyInvoice(entity, input);
        return toView(invoicePresets.save(entity));
    }

    @Transactional
    public InvoicePresetView updateInvoicePreset(Long id, InvoicePresetInput input) {
        PromotionInvoicePreset entity =
                invoicePresets
                        .findById(id)
                        .orElseThrow(
                                () ->
                                        new ApiException(
                                                HttpStatus.NOT_FOUND,
                                                "PRESET_NOT_FOUND",
                                                "Không tìm thấy mức khuyến mãi hóa đơn."));
        if (input.active() != null
                && input.tierName() == null
                && input.minimumInvoiceAmount() == null
                && input.discountPercent() == null
                && input.maxDiscountAmount() == null) {
            entity.setActive(input.active());
        } else {
            applyInvoice(entity, input);
        }
        return toView(invoicePresets.save(entity));
    }

    @Transactional
    public void deleteInvoicePreset(Long id) {
        if (!invoicePresets.existsById(id)) {
            throw new ApiException(
                    HttpStatus.NOT_FOUND,
                    "PRESET_NOT_FOUND",
                    "Không tìm thấy mức khuyến mãi hóa đơn.");
        }
        invoicePresets.deleteById(id);
    }

    @Transactional
    public ProductPresetView createProductPreset(ProductPresetInput input) {
        if (input == null || input.productId() == null || !products.existsById(input.productId())) {
            throw invalid("Vui lòng chọn sản phẩm hợp lệ.");
        }
        if (productPresets.findByProductId(input.productId()).isPresent()) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "PRODUCT_PRESET_DUPLICATE",
                    "Sản phẩm này đã có gói khuyến mãi.");
        }
        PromotionProductPreset entity = new PromotionProductPreset();
        applyProduct(entity, input);
        return toView(productPresets.save(entity));
    }

    @Transactional
    public ProductPresetView updateProductPreset(Long id, ProductPresetInput input) {
        PromotionProductPreset entity =
                productPresets
                        .findById(id)
                        .orElseThrow(
                                () ->
                                        new ApiException(
                                                HttpStatus.NOT_FOUND,
                                                "PRESET_NOT_FOUND",
                                                "Không tìm thấy gói khuyến mãi sản phẩm."));
        if (input.active() != null
                && input.productId() == null
                && input.discountPercent() == null
                && input.quantityLimit() == null) {
            entity.setActive(input.active());
        } else {
            applyProduct(entity, input);
        }
        return toView(productPresets.save(entity));
    }

    @Transactional
    public void deleteProductPreset(Long id) {
        if (!productPresets.existsById(id)) {
            throw new ApiException(
                    HttpStatus.NOT_FOUND,
                    "PRESET_NOT_FOUND",
                    "Không tìm thấy gói khuyến mãi sản phẩm.");
        }
        productPresets.deleteById(id);
    }

    private void applyInvoice(PromotionInvoicePreset entity, InvoicePresetInput input) {
        if (input == null) throw invalid("Thiếu dữ liệu mức khuyến mãi.");
        String tierName = input.tierName() == null ? "" : input.tierName().trim();
        if (tierName.isEmpty() || tierName.length() > 60) {
            throw invalid("Tên mức phải từ 1 đến 60 ký tự.");
        }
        if (input.minimumInvoiceAmount() == null
                || input.minimumInvoiceAmount().signum() < 0
                || input.minimumInvoiceAmount().compareTo(MAX_INVOICE_AMOUNT) > 0) {
            throw invalid("Hóa đơn tối thiểu không hợp lệ.");
        }
        validatePercent(input.discountPercent());
        BigDecimal cap = input.maxDiscountAmount();
        if (cap != null
                && (cap.signum() <= 0
                        || cap.compareTo(MAX_INVOICE_AMOUNT) > 0
                        || cap.stripTrailingZeros().scale() > 2)) {
            throw invalid("Mức giảm tối đa phải lớn hơn 0 và có tối đa 2 chữ số thập phân.");
        }
        entity.setMaxDiscountAmount(cap);
        entity.setTierName(tierName);
        entity.setMinimumInvoiceAmount(input.minimumInvoiceAmount());
        entity.setDiscountPercent(input.discountPercent());
        if (input.active() != null) entity.setActive(input.active());
    }

    private void applyProduct(PromotionProductPreset entity, ProductPresetInput input) {
        if (input == null || input.productId() == null || !products.existsById(input.productId())) {
            throw invalid("Vui lòng chọn sản phẩm hợp lệ.");
        }
        validatePercent(input.discountPercent());
        if (input.quantityLimit() != null && input.quantityLimit() < 1) {
            throw invalid("Số lượng giới hạn phải lớn hơn 0.");
        }
        entity.setProductId(input.productId());
        entity.setDiscountPercent(input.discountPercent());
        entity.setQuantityLimit(input.quantityLimit());
        if (input.active() != null) entity.setActive(input.active());
    }

    private static void validatePercent(BigDecimal value) {
        if (value == null || value.signum() <= 0 || value.compareTo(MAX_PERCENT) > 0) {
            throw invalid("Phần trăm giảm phải lớn hơn 0 và tối đa 100.");
        }
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "PROMOTION_LIBRARY_VALIDATION", message);
    }

    private InvoicePresetView toView(PromotionInvoicePreset entity) {
        return new InvoicePresetView(
                entity.getId(),
                entity.getTierName(),
                entity.getMinimumInvoiceAmount(),
                entity.getDiscountPercent(),
                entity.isActive(),
                entity.getMaxDiscountAmount());
    }

    private ProductPresetView toView(PromotionProductPreset entity) {
        return new ProductPresetView(
                entity.getId(),
                entity.getProductId(),
                entity.getDiscountPercent(),
                entity.getQuantityLimit(),
                entity.isActive());
    }

    public record InvoicePresetInput(
            String tierName,
            BigDecimal minimumInvoiceAmount,
            BigDecimal discountPercent,
            Boolean active,
            BigDecimal maxDiscountAmount) {}

    public record ProductPresetInput(
            Long productId, BigDecimal discountPercent, Integer quantityLimit, Boolean active) {}

    public record InvoicePresetView(
            Long id,
            String tierName,
            BigDecimal minimumInvoiceAmount,
            BigDecimal discountPercent,
            boolean active,
            BigDecimal maxDiscountAmount) {}

    public record ProductPresetView(
            Long id,
            Long productId,
            BigDecimal discountPercent,
            Integer quantityLimit,
            boolean active) {}

    @Transactional
    public void updateCatalogSaleLimit(Long id, CatalogSaleLimitInput input) {
        if (input == null || (input.quantityLimit() != null && input.quantityLimit() < 1)) {
            throw invalid("Giới hạn phải là số nguyên lớn hơn 0.");
        }
        var product =
                products.findLockedById(id)
                        .filter(
                                p ->
                                        p.isActive()
                                                && p.getPrice() != null
                                                && p.getConfiguredSalePrice() != null
                                                && p.getConfiguredSalePrice().signum() > 0
                                                && p.getConfiguredSalePrice()
                                                                .compareTo(p.getPrice())
                                                        < 0)
                        .orElseThrow(
                                () ->
                                        new ApiException(
                                                HttpStatus.NOT_FOUND,
                                                "SALE_PRODUCT_NOT_FOUND",
                                                "Sản phẩm chưa có giá ưu đãi."));
        product.setCatalogSaleLimit(input.quantityLimit());
    }

    public record CatalogSaleLimitInput(Integer quantityLimit) {}

    public record CatalogSaleProductView(
            Long productId,
            String productName,
            BigDecimal regularPrice,
            BigDecimal salePrice,
            Integer quantityLimit,
            int usedQuantity) {}

    public record CampaignProductOfferView(
            Long ruleId,
            Long productId,
            String productName,
            BigDecimal regularPrice,
            BigDecimal salePrice,
            BigDecimal discountPercent,
            Integer quantityLimit,
            Integer usedQuantity,
            String campaignCode,
            String campaignName,
            LocalDate campaignStartDate,
            LocalDate campaignEndDate) {}

    public record LibraryView(
            List<InvoicePresetView> invoicePresets,
            List<ProductPresetView> productPresets,
            List<CatalogSaleProductView> catalogSaleProducts,
            List<CampaignProductOfferView> currentCampaignProductOffers) {}
}
