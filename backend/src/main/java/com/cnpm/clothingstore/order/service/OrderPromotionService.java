package com.cnpm.clothingstore.order.service;

import com.cnpm.clothingstore.service.*;

import com.cnpm.clothingstore.entity.Order;
import com.cnpm.clothingstore.entity.OrderItem;
import com.cnpm.clothingstore.entity.OrderPromotionDetail;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;

@Service
public class OrderPromotionService {
    private static final ZoneId STORE_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final BigDecimal HUNDRED = new BigDecimal("100");
    private final NamedParameterJdbcTemplate db;

    public OrderPromotionService(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    @Transactional
    public BigDecimal applyCampaignPromotions(Order order, BigDecimal subtotal, Instant now) {
        LocalDate today = now.atZone(STORE_ZONE).toLocalDate();
        BigDecimal totalProductDiscount = BigDecimal.ZERO;

        for (OrderItem item : order.getItems()) {
            Long productId = item.getProduct().getId();
            List<Map<String, Object>> candidates =
                    db.queryForList(
                            "SELECT r.id AS rule_id, r.discount_percent, r.quantity_limit, r.used_quantity, "
                                    + "c.id AS campaign_id, c.campaign_code, c.name AS campaign_name "
                                    + "FROM promotion_product_rules r "
                                    + "JOIN promotion_campaigns c ON c.id = r.campaign_id "
                                    + "WHERE r.product_id = :productId AND c.start_date <= :today AND c.end_date >= :today "
                                    + "AND (r.quantity_limit IS NULL OR r.used_quantity < r.quantity_limit) "
                                    + "ORDER BY r.discount_percent DESC, r.id ASC LIMIT 1",
                            Map.of("productId", productId, "today", java.sql.Date.valueOf(today)));
            if (candidates.isEmpty()) continue;

            Map<String, Object> best = candidates.get(0);
            Long ruleId = ((Number) best.get("rule_id")).longValue();
            BigDecimal percent = (BigDecimal) best.get("discount_percent");
            Number limitNum = (Number) best.get("quantity_limit");
            int used = ((Number) best.get("used_quantity")).intValue();
            int eligibleQty = item.getQuantity();
            if (limitNum != null) {
                int remaining = Math.max(0, limitNum.intValue() - used);
                eligibleQty = Math.min(item.getQuantity(), remaining);
                if (eligibleQty <= 0) continue;
                int updated =
                        db.update(
                                "UPDATE promotion_product_rules SET used_quantity = used_quantity + :qty "
                                        + "WHERE id = :id AND (quantity_limit IS NULL OR used_quantity + :qty <= quantity_limit)",
                                Map.of("qty", eligibleQty, "id", ruleId));
                if (updated == 0) continue;
            }

            BigDecimal lineDiscount =
                    CampaignProductPricing.discount(item.getUnitPrice(), eligibleQty, percent);
            if (lineDiscount.signum() <= 0) continue;

            totalProductDiscount = totalProductDiscount.add(lineDiscount);
            OrderPromotionDetail detail = new OrderPromotionDetail();
            detail.setOrder(order);
            detail.setCampaignId(((Number) best.get("campaign_id")).longValue());
            detail.setCampaignCode((String) best.get("campaign_code"));
            detail.setCampaignName((String) best.get("campaign_name"));
            detail.setRuleType("PRODUCT");
            detail.setTargetLabel(item.getProduct().getName() + " (SL giảm: " + eligibleQty + ")");
            detail.setDiscountPercent(percent);
            detail.setDiscountAmount(lineDiscount);
            detail.setProductRuleId(ruleId);
            detail.setAppliedQuantity(eligibleQty);
            detail.setCreatedAt(now);
            order.getPromotionDetails().add(detail);
        }

        BigDecimal afterProduct = subtotal.subtract(totalProductDiscount).max(BigDecimal.ZERO);
        BigDecimal invoiceDiscount = BigDecimal.ZERO;
        if (afterProduct.signum() > 0) {
            List<Map<String, Object>> invoiceCandidates =
                    db.queryForList(
                            "SELECT r.id AS rule_id, r.minimum_invoice_amount, r.discount_percent, r.tier_name, r.max_discount_amount, "
                                    + "c.id AS campaign_id, c.campaign_code, c.name AS campaign_name "
                                    + "FROM promotion_invoice_rules r "
                                    + "JOIN promotion_campaigns c ON c.id = r.campaign_id "
                                    + "WHERE c.start_date <= :today AND c.end_date >= :today "
                                    + "AND r.minimum_invoice_amount <= :amount "
                                    + "ORDER BY LEAST(:amount * r.discount_percent / 100, COALESCE(r.max_discount_amount, :amount)) DESC, r.discount_percent DESC, r.minimum_invoice_amount DESC, r.id ASC LIMIT 1",
                            Map.of("today", java.sql.Date.valueOf(today), "amount", afterProduct));
            if (!invoiceCandidates.isEmpty()) {
                Map<String, Object> bestInvoice = invoiceCandidates.get(0);
                BigDecimal percent = (BigDecimal) bestInvoice.get("discount_percent");
                invoiceDiscount =
                        afterProduct.multiply(percent).divide(HUNDRED, 2, RoundingMode.HALF_UP);
                BigDecimal cap = (BigDecimal) bestInvoice.get("max_discount_amount");
                if (cap != null) invoiceDiscount = invoiceDiscount.min(cap);
                if (invoiceDiscount.signum() > 0) {
                    String tierName = (String) bestInvoice.get("tier_name");
                    BigDecimal minAmt = (BigDecimal) bestInvoice.get("minimum_invoice_amount");
                    String label =
                            (tierName != null && !tierName.isBlank() ? tierName + " · " : "")
                                    + "Đơn từ "
                                    + minAmt.stripTrailingZeros().toPlainString()
                                    + " đ";
                    OrderPromotionDetail detail = new OrderPromotionDetail();
                    detail.setOrder(order);
                    detail.setCampaignId(((Number) bestInvoice.get("campaign_id")).longValue());
                    detail.setCampaignCode((String) bestInvoice.get("campaign_code"));
                    detail.setCampaignName((String) bestInvoice.get("campaign_name"));
                    detail.setRuleType("INVOICE");
                    detail.setTargetLabel(label);
                    detail.setDiscountPercent(percent);
                    detail.setDiscountAmount(invoiceDiscount);
                    detail.setCreatedAt(now);
                    order.getPromotionDetails().add(detail);
                }
            }
        }

        return totalProductDiscount.add(invoiceDiscount);
    }

    @Transactional
    public void releaseOrderPromotions(Order order) {
        if (order == null || order.getId() == null) return;
        List<Map<String, Object>> toRelease =
                db.queryForList(
                        "SELECT id, product_rule_id, applied_quantity FROM order_promotion_details "
                                + "WHERE order_id = :orderId AND rule_type = 'PRODUCT' "
                                + "AND product_rule_id IS NOT NULL AND applied_quantity > 0 AND released_at IS NULL",
                        Map.of("orderId", order.getId()));
        Timestamp now = Timestamp.from(Instant.now());
        for (Map<String, Object> row : toRelease) {
            Long detailId = ((Number) row.get("id")).longValue();
            Long ruleId = ((Number) row.get("product_rule_id")).longValue();
            int qty = ((Number) row.get("applied_quantity")).intValue();
            db.update(
                    "UPDATE promotion_product_rules SET used_quantity = GREATEST(0, used_quantity - :qty) WHERE id = :ruleId",
                    Map.of("qty", qty, "ruleId", ruleId));
            db.update(
                    "UPDATE order_promotion_details SET released_at = :now WHERE id = :id",
                    Map.of("now", now, "id", detailId));
        }
    }
}
