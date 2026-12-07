package com.cnpm.clothingstore.promotion.service;

import com.cnpm.clothingstore.service.*;

import com.cnpm.clothingstore.entity.PromotionCampaign;
import com.cnpm.clothingstore.entity.PromotionInvoiceRule;
import com.cnpm.clothingstore.entity.PromotionProductRule;
import com.cnpm.clothingstore.entity.PromotionVoucherRule;
import com.cnpm.clothingstore.entity.StoreVoucher;
import com.cnpm.clothingstore.exception.ApiException;
import com.cnpm.clothingstore.repository.CampaignRuleCount;
import com.cnpm.clothingstore.repository.ProductRepository;
import com.cnpm.clothingstore.repository.PromotionCampaignRepository;
import com.cnpm.clothingstore.repository.PromotionInvoiceRuleRepository;
import com.cnpm.clothingstore.repository.PromotionProductRuleRepository;
import com.cnpm.clothingstore.repository.PromotionVoucherRuleRepository;
import com.cnpm.clothingstore.repository.StoreVoucherRepository;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
public class PromotionCampaignService extends AdminServiceSupport {
    private static final BigDecimal MAX_PERCENT = new BigDecimal("100.00");
    private static final BigDecimal MAX_INVOICE_AMOUNT = new BigDecimal("9999999999999.99");

    private final PromotionCampaignRepository campaigns;
    private final PromotionProductRuleRepository productRules;
    private final PromotionInvoiceRuleRepository invoiceRules;
    private final PromotionVoucherRuleRepository voucherRules;
    private final ProductRepository products;
    private final StoreVoucherRepository vouchers;

    public PromotionCampaignService(
            PromotionCampaignRepository campaigns,
            PromotionProductRuleRepository productRules,
            PromotionInvoiceRuleRepository invoiceRules,
            PromotionVoucherRuleRepository voucherRules,
            ProductRepository products,
            StoreVoucherRepository vouchers) {
        this.campaigns = campaigns;
        this.productRules = productRules;
        this.invoiceRules = invoiceRules;
        this.voucherRules = voucherRules;
        this.products = products;
        this.vouchers = vouchers;
    }

    @Transactional(readOnly = true)
    public Page<CampaignSummary> list(String search, int page, int size) {
        if (page < 0 || size < 1 || size > 100) throw invalid("Phân trang không hợp lệ.");
        Pageable pageable = PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "id"));
        String term = search == null ? "" : search.trim();
        Page<PromotionCampaign> results =
                term.isEmpty()
                        ? campaigns.findAll(pageable)
                        : campaigns.findByCodeContainingIgnoreCaseOrNameContainingIgnoreCase(
                                term, term, pageable);
        List<Long> campaignIds =
                results.getContent().stream().map(PromotionCampaign::getId).toList();
        Map<Long, Long> productCounts =
                groupedCounts(campaignIds, productRules::countGroupedByCampaignIds);
        Map<Long, Long> invoiceCounts =
                groupedCounts(campaignIds, invoiceRules::countGroupedByCampaignIds);
        Map<Long, Long> voucherCounts =
                groupedCounts(campaignIds, voucherRules::countGroupedByCampaignIds);
        return results.map(
                campaign -> summary(campaign, productCounts, invoiceCounts, voucherCounts));
    }

    @Transactional(readOnly = true)
    public CampaignDetail get(Long id) {
        return detail(campaign(id));
    }

    @Transactional
    public CampaignDetail create(CampaignWriteInput input) {
        ValidatedInput value = validate(input);
        if (campaigns.findByCodeIgnoreCase(value.code()).isPresent()) {
            throw new ApiException(
                    HttpStatus.CONFLICT, "PROMOTION_CODE_DUPLICATE", "Mã chiến dịch đã tồn tại.");
        }

        PromotionCampaign campaign = new PromotionCampaign();
        campaign.setCode(value.code());
        apply(campaign, value);
        campaigns.saveAndFlush(campaign);
        saveRules(campaign.getId(), value);

        CampaignDetail saved = detail(campaign);
        audit("CREATE", "PROMOTION_CAMPAIGN", campaign.getId(), Map.of(), auditSnapshot(saved));
        return saved;
    }

    @Transactional
    public CampaignDetail replace(Long id, CampaignWriteInput input) {
        PromotionCampaign campaign =
                campaigns.lockById(id).orElseThrow(PromotionCampaignService::notFound);
        if (input == null) throw invalid("Vui lòng nhập thông tin chiến dịch.");
        if (input.code() != null
                && !input.code().isBlank()
                && !campaign.getCode().equals(normalizeCode(input.code()))) {
            throw invalid("Không được đổi mã chiến dịch đã tạo.");
        }
        ValidatedInput value =
                validate(
                        new CampaignWriteInput(
                                campaign.getCode(),
                                input.name(),
                                input.startDate(),
                                input.endDate(),
                                input.productRules(),
                                input.invoiceRules(),
                                input.voucherRules()));
        var existingProducts = productRules.lockCampaignRules(id);
        var before = auditSnapshot(detail(campaign));
        apply(campaign, value);
        saveRules(id, value, existingProducts);
        CampaignDetail updated = detail(campaign);
        audit(
                "UPDATE",
                "PROMOTION_CAMPAIGN",
                id,
                AuditTrail.snapshot(before),
                auditSnapshot(updated));
        return updated;
    }

    @Transactional
    public void updateProductRule(Long campaignId, Long ruleId, ProductRuleInput input) {
        PromotionCampaign campaign =
                campaigns.lockById(campaignId).orElseThrow(PromotionCampaignService::notFound);
        PromotionProductRule rule =
                productRules
                        .findByIdAndCampaignId(ruleId, campaignId)
                        .orElseThrow(PromotionCampaignService::ruleNotFound);
        if (input == null || !rule.getProductId().equals(input.productId())) {
            throw invalid("Không được đổi sản phẩm của quy tắc hiện có.");
        }
        validateProductRules(List.of(input));
        if (input.quantityLimit() != null && input.quantityLimit() < rule.getUsedQuantity()) {
            throw invalid("Số lượng giới hạn phải từ số lượng đã dùng trở lên.");
        }
        var before = auditSnapshot(detail(campaign));
        rule.setDiscountPercent(input.discountPercent());
        rule.setQuantityLimit(input.quantityLimit());
        audit(
                "UPDATE",
                "PROMOTION_CAMPAIGN",
                campaignId,
                AuditTrail.snapshot(before),
                auditSnapshot(detail(campaign)));
    }

    @Transactional
    public void updateInvoiceRule(Long campaignId, Long ruleId, InvoiceRuleInput input) {
        PromotionCampaign campaign =
                campaigns.lockById(campaignId).orElseThrow(PromotionCampaignService::notFound);
        if (input == null) throw invalid("Vui lòng nhập mức khuyến mãi hóa đơn.");
        var rules = invoiceRules.findByCampaignIdOrderByIdAsc(campaignId);
        var rule =
                rules.stream()
                        .filter(item -> item.getId().equals(ruleId))
                        .findFirst()
                        .orElseThrow(PromotionCampaignService::ruleNotFound);
        var proposed = new ArrayList<InvoiceRuleInput>();
        for (var item : rules) {
            proposed.add(
                    item.getId().equals(ruleId)
                            ? input
                            : new InvoiceRuleInput(
                                    item.getMinimumInvoiceAmount(),
                                    item.getDiscountPercent(),
                                    item.getTierName(),
                                    item.getMaxDiscountAmount()));
        }
        validateInvoiceRules(proposed);
        var before = auditSnapshot(detail(campaign));
        rule.setTierName(
                input.tierName() == null || input.tierName().isBlank()
                        ? rule.getTierName()
                        : input.tierName().trim());
        rule.setMinimumInvoiceAmount(input.minimumInvoiceAmount());
        rule.setDiscountPercent(input.discountPercent());
        rule.setMaxDiscountAmount(input.maxDiscountAmount());
        audit(
                "UPDATE",
                "PROMOTION_CAMPAIGN",
                campaignId,
                AuditTrail.snapshot(before),
                auditSnapshot(detail(campaign)));
    }

    @Transactional
    public void delete(Long id) {
        PromotionCampaign campaign =
                campaigns.lockById(id).orElseThrow(PromotionCampaignService::notFound);
        CampaignDetail beforeDetail = detail(campaign);
        campaigns.delete(campaign);
        audit(
                "DELETE",
                "PROMOTION_CAMPAIGN",
                id,
                AuditTrail.snapshot(auditSnapshot(beforeDetail)),
                null);
    }

    private ValidatedInput validate(CampaignWriteInput input) {
        if (input == null) throw invalid("Vui lòng nhập thông tin chiến dịch.");

        String code = normalizeCode(input.code());
        if (code.isEmpty()) throw invalid("Vui lòng nhập mã chiến dịch.");
        if (code.length() > 40) throw invalid("Mã chiến dịch tối đa 40 ký tự.");

        String name = input.name() == null ? "" : input.name().trim();
        if (name.isEmpty()) throw invalid("Vui lòng nhập tên chiến dịch.");
        if (name.length() > 150) throw invalid("Tên chiến dịch tối đa 150 ký tự.");
        LocalDate startDate = input.startDate();
        LocalDate endDate = input.endDate();
        if (startDate == null || endDate == null)
            throw invalid("Vui lòng nhập ngày bắt đầu và ngày kết thúc.");
        if (endDate.isBefore(startDate))
            throw invalid("Ngày kết thúc phải từ ngày bắt đầu trở đi.");

        List<ProductRuleInput> productsInput =
                input.productRules() == null ? List.of() : input.productRules();
        List<InvoiceRuleInput> invoicesInput =
                input.invoiceRules() == null ? List.of() : input.invoiceRules();
        List<VoucherRuleInput> vouchersInput =
                input.voucherRules() == null ? List.of() : input.voucherRules();
        validateProductRules(productsInput);
        validateInvoiceRules(invoicesInput);
        validateVoucherRules(vouchersInput);

        return new ValidatedInput(
                code,
                name,
                startDate,
                endDate,
                List.copyOf(productsInput),
                List.copyOf(invoicesInput),
                List.copyOf(vouchersInput));
    }

    private void validateProductRules(List<ProductRuleInput> values) {
        Set<Long> ids = new HashSet<>();
        for (ProductRuleInput value : values) {
            if (value == null || value.productId() == null || value.productId() < 1) {
                throw invalid("Vui lòng chọn sản phẩm cho từng quy tắc.");
            }
            validatePercent(value.discountPercent());
            if (value.quantityLimit() != null && value.quantityLimit() < 1) {
                throw invalid("Số lượng giới hạn giảm giá phải lớn hơn 0.");
            }
            if (!ids.add(value.productId()))
                throw invalid("Không được lặp sản phẩm trong cùng chiến dịch.");
        }
        if (products.findAllById(ids).size() != ids.size())
            throw invalid("Có sản phẩm không tồn tại.");
    }

    private void validateInvoiceRules(List<InvoiceRuleInput> values) {
        Set<BigDecimal> thresholds = new HashSet<>();
        for (InvoiceRuleInput value : values) {
            if (value == null
                    || value.minimumInvoiceAmount() == null
                    || value.minimumInvoiceAmount().signum() < 0
                    || value.minimumInvoiceAmount().compareTo(MAX_INVOICE_AMOUNT) > 0
                    || value.minimumInvoiceAmount().stripTrailingZeros().scale() > 2) {
                throw invalid(
                        "Ngưỡng hóa đơn phải là số tiền không âm, tối đa 2 chữ số thập phân.");
            }
            if (value.tierName() != null && value.tierName().trim().length() > 60) {
                throw invalid("Tên mức hóa đơn tối đa 60 ký tự.");
            }
            validatePercent(value.discountPercent());
            BigDecimal cap = value.maxDiscountAmount();
            if (cap != null
                    && (cap.signum() <= 0
                            || cap.compareTo(MAX_INVOICE_AMOUNT) > 0
                            || cap.stripTrailingZeros().scale() > 2)) {
                throw invalid("Mức giảm tối đa phải lớn hơn 0 và có tối đa 2 chữ số thập phân.");
            }
            if (!thresholds.add(value.minimumInvoiceAmount().stripTrailingZeros())) {
                throw invalid("Không được lặp ngưỡng hóa đơn trong cùng chiến dịch.");
            }
        }
    }

    private void validateVoucherRules(List<VoucherRuleInput> values) {
        Set<Long> ids = new HashSet<>();
        for (VoucherRuleInput value : values) {
            if (value == null || value.voucherId() == null || value.voucherId() < 1) {
                throw invalid("Vui lòng chọn voucher cho từng quy tắc.");
            }
            if (!ids.add(value.voucherId()))
                throw invalid("Không được lặp voucher trong cùng chiến dịch.");
        }
        if (vouchers.findAllById(ids).size() != ids.size())
            throw invalid("Có voucher không tồn tại.");
    }

    private static void validatePercent(BigDecimal value) {
        if (value == null
                || value.signum() <= 0
                || value.compareTo(MAX_PERCENT) > 0
                || value.stripTrailingZeros().scale() > 2) {
            throw invalid(
                    "Phần trăm giảm phải lớn hơn 0, tối đa 100 và không quá 2 chữ số thập phân.");
        }
    }

    private void apply(PromotionCampaign campaign, ValidatedInput value) {
        campaign.setCode(value.code());
        campaign.setName(value.name());
        campaign.setStartDate(value.startDate());
        campaign.setEndDate(value.endDate());
    }

    private void saveRules(Long campaignId, ValidatedInput value) {
        saveRules(campaignId, value, List.of());
    }

    private void saveRules(
            Long campaignId, ValidatedInput value, List<PromotionProductRule> existingProducts) {
        var productsById =
                existingProducts.stream()
                        .collect(
                                Collectors.toMap(
                                        PromotionProductRule::getProductId, Function.identity()));
        List<PromotionProductRule> productEntities = new ArrayList<>();
        for (ProductRuleInput input : value.productRules()) {
            PromotionProductRule rule = productsById.remove(input.productId());
            if (rule == null) {
                rule = new PromotionProductRule();
                rule.setCampaignId(campaignId);
                rule.setProductId(input.productId());
            }
            if (input.quantityLimit() != null && input.quantityLimit() < rule.getUsedQuantity()) {
                throw invalid("Số lượng giới hạn phải từ số lượng đã dùng trở lên.");
            }
            rule.setDiscountPercent(input.discountPercent());
            rule.setQuantityLimit(input.quantityLimit());
            productEntities.add(rule);
        }
        if (productsById.values().stream().anyMatch(rule -> rule.getUsedQuantity() > 0)) {
            throw invalid("Không thể gỡ sản phẩm đã có lượt dùng ưu đãi.");
        }
        productRules.deleteAll(productsById.values());
        productRules.saveAll(productEntities);

        var invoicesByThreshold =
                invoiceRules.findByCampaignIdOrderByIdAsc(campaignId).stream()
                        .collect(
                                Collectors.toMap(
                                        rule -> rule.getMinimumInvoiceAmount().stripTrailingZeros(),
                                        Function.identity()));
        List<PromotionInvoiceRule> invoiceEntities = new ArrayList<>();
        int tierIndex = 1;
        for (InvoiceRuleInput input : value.invoiceRules()) {
            PromotionInvoiceRule rule =
                    invoicesByThreshold.remove(input.minimumInvoiceAmount().stripTrailingZeros());
            if (rule == null) rule = new PromotionInvoiceRule();
            rule.setCampaignId(campaignId);
            rule.setMinimumInvoiceAmount(input.minimumInvoiceAmount());
            rule.setMaxDiscountAmount(input.maxDiscountAmount());
            rule.setDiscountPercent(input.discountPercent());
            String tier = input.tierName() == null ? "" : input.tierName().trim();
            rule.setTierName(tier.isEmpty() ? "Mức " + tierIndex : tier);
            tierIndex++;
            invoiceEntities.add(rule);
        }
        invoiceRules.deleteAll(invoicesByThreshold.values());
        invoiceRules.saveAll(invoiceEntities);

        var existingVouchers =
                voucherRules.findByCampaignIdOrderByIdAsc(campaignId).stream()
                        .collect(
                                Collectors.toMap(
                                        PromotionVoucherRule::getVoucherId, Function.identity()));
        var voucherById =
                findVouchers(
                        value.voucherRules().stream().map(VoucherRuleInput::voucherId).toList());
        List<PromotionVoucherRule> voucherEntities = new ArrayList<>();
        for (VoucherRuleInput input : value.voucherRules()) {
            PromotionVoucherRule rule = existingVouchers.remove(input.voucherId());
            if (rule != null) continue;
            rule = new PromotionVoucherRule();
            rule.setCampaignId(campaignId);
            rule.setVoucherId(input.voucherId());
            StoreVoucher voucher = voucherById.get(input.voucherId());
            if (voucher == null) throw invalid("Có voucher không tồn tại.");
            // The legacy column requires a percentage. Actual discounts use the linked voucher.
            rule.setDiscountPercent(
                    "PERCENTAGE".equals(voucher.getDiscountType())
                            ? voucher.getDiscountValue()
                            : MAX_PERCENT);
            voucherEntities.add(rule);
        }
        voucherRules.deleteAll(existingVouchers.values());
        voucherRules.saveAll(voucherEntities);
    }

    private CampaignDetail detail(PromotionCampaign campaign) {
        List<ProductRuleView> productViews =
                productRules.findByCampaignIdOrderByIdAsc(campaign.getId()).stream()
                        .map(
                                rule ->
                                        new ProductRuleView(
                                                rule.getId(),
                                                rule.getProductId(),
                                                rule.getDiscountPercent(),
                                                rule.getQuantityLimit(),
                                                rule.getUsedQuantity()))
                        .toList();
        List<InvoiceRuleView> invoiceViews =
                invoiceRules.findByCampaignIdOrderByIdAsc(campaign.getId()).stream()
                        .sorted(
                                java.util.Comparator.comparing(
                                        PromotionInvoiceRule::getMinimumInvoiceAmount))
                        .map(
                                rule ->
                                        new InvoiceRuleView(
                                                rule.getId(),
                                                rule.getMinimumInvoiceAmount(),
                                                rule.getDiscountPercent(),
                                                rule.getTierName(),
                                                rule.getMaxDiscountAmount()))
                        .toList();
        var linkedRules = voucherRules.findByCampaignIdOrderByIdAsc(campaign.getId());
        var voucherById =
                findVouchers(linkedRules.stream().map(PromotionVoucherRule::getVoucherId).toList());
        List<VoucherRuleView> voucherViews =
                linkedRules.stream()
                        .map(
                                rule -> {
                                    var voucher = voucherById.get(rule.getVoucherId());
                                    return new VoucherRuleView(
                                            rule.getId(),
                                            voucher.getId(),
                                            voucher.getCode(),
                                            voucher.getDiscountType(),
                                            voucher.getDiscountValue(),
                                            voucher.getMaxDiscountAmount());
                                })
                        .toList();
        return new CampaignDetail(
                campaign.getId(),
                campaign.getCode(),
                campaign.getName(),
                campaign.getStartDate(),
                campaign.getEndDate(),
                productViews,
                invoiceViews,
                voucherViews);
    }

    private Map<Long, StoreVoucher> findVouchers(List<Long> ids) {
        if (ids.isEmpty()) return Map.of();
        return vouchers.findAllById(ids).stream()
                .collect(Collectors.toMap(StoreVoucher::getId, Function.identity()));
    }

    private Map<Long, Long> groupedCounts(
            List<Long> campaignIds, Function<List<Long>, List<CampaignRuleCount>> query) {
        if (campaignIds.isEmpty()) return Map.of();
        return query.apply(campaignIds).stream()
                .collect(
                        Collectors.toMap(
                                CampaignRuleCount::getCampaignId, CampaignRuleCount::getRuleCount));
    }

    private CampaignSummary summary(
            PromotionCampaign campaign,
            Map<Long, Long> productCounts,
            Map<Long, Long> invoiceCounts,
            Map<Long, Long> voucherCounts) {
        return new CampaignSummary(
                campaign.getId(),
                campaign.getCode(),
                campaign.getName(),
                campaign.getStartDate(),
                campaign.getEndDate(),
                productCounts.getOrDefault(campaign.getId(), 0L),
                invoiceCounts.getOrDefault(campaign.getId(), 0L),
                voucherCounts.getOrDefault(campaign.getId(), 0L));
    }

    private AuditTrail.PromotionCampaignSnapshot auditSnapshot(CampaignDetail detail) {
        return new AuditTrail.PromotionCampaignSnapshot(
                detail.id(),
                detail.code(),
                detail.name(),
                detail.startDate(),
                detail.endDate(),
                detail.productRules().stream()
                        .map(
                                rule ->
                                        new AuditTrail.PromotionProductRuleSnapshot(
                                                rule.productId(),
                                                rule.discountPercent(),
                                                rule.quantityLimit()))
                        .toList(),
                detail.invoiceRules().stream()
                        .map(
                                rule ->
                                        new AuditTrail.PromotionInvoiceRuleSnapshot(
                                                rule.minimumInvoiceAmount(),
                                                rule.discountPercent(),
                                                rule.tierName(),
                                                rule.maxDiscountAmount()))
                        .toList(),
                detail.voucherRules().stream()
                        .map(
                                rule ->
                                        new AuditTrail.PromotionVoucherRuleSnapshot(
                                                rule.voucherId(),
                                                rule.discountType(),
                                                rule.discountValue(),
                                                rule.maxDiscountAmount()))
                        .toList());
    }

    private PromotionCampaign campaign(Long id) {
        return campaigns.findById(id).orElseThrow(PromotionCampaignService::notFound);
    }

    private static String normalizeCode(String code) {
        return code == null ? "" : code.trim().toUpperCase(Locale.ROOT);
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "PROMOTION_VALIDATION", message);
    }

    private static ApiException notFound() {
        return new ApiException(
                HttpStatus.NOT_FOUND, "PROMOTION_NOT_FOUND", "Không tìm thấy chiến dịch.");
    }

    private static ApiException ruleNotFound() {
        return new ApiException(
                HttpStatus.NOT_FOUND,
                "PROMOTION_RULE_NOT_FOUND",
                "Không tìm thấy quy tắc khuyến mãi.");
    }

    private record ValidatedInput(
            String code,
            String name,
            LocalDate startDate,
            LocalDate endDate,
            List<ProductRuleInput> productRules,
            List<InvoiceRuleInput> invoiceRules,
            List<VoucherRuleInput> voucherRules) {}

    public record ProductRuleInput(
            Long productId, BigDecimal discountPercent, Integer quantityLimit) {}

    public record InvoiceRuleInput(
            BigDecimal minimumInvoiceAmount,
            BigDecimal discountPercent,
            String tierName,
            BigDecimal maxDiscountAmount) {}

    public record VoucherRuleInput(Long voucherId) {}

    public record CampaignWriteInput(
            String code,
            String name,
            LocalDate startDate,
            LocalDate endDate,
            List<ProductRuleInput> productRules,
            List<InvoiceRuleInput> invoiceRules,
            List<VoucherRuleInput> voucherRules) {}

    public record ProductRuleView(
            Long id,
            Long productId,
            BigDecimal discountPercent,
            Integer quantityLimit,
            int usedQuantity) {}

    public record InvoiceRuleView(
            Long id,
            BigDecimal minimumInvoiceAmount,
            BigDecimal discountPercent,
            String tierName,
            BigDecimal maxDiscountAmount) {}

    public record VoucherRuleView(
            Long id,
            Long voucherId,
            String code,
            String discountType,
            BigDecimal discountValue,
            BigDecimal maxDiscountAmount) {}

    public record CampaignSummary(
            Long id,
            String code,
            String name,
            LocalDate startDate,
            LocalDate endDate,
            long productRuleCount,
            long invoiceRuleCount,
            long voucherRuleCount) {}

    public record CampaignDetail(
            Long id,
            String code,
            String name,
            LocalDate startDate,
            LocalDate endDate,
            List<ProductRuleView> productRules,
            List<InvoiceRuleView> invoiceRules,
            List<VoucherRuleView> voucherRules) {}
}
