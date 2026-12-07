package com.cnpm.clothingstore.repository;

import com.cnpm.clothingstore.entity.PromotionProductRule;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.time.LocalDate;

public interface PromotionProductRuleRepository extends JpaRepository<PromotionProductRule, Long> {
    List<PromotionProductRule> findByCampaignIdOrderByIdAsc(Long campaignId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from PromotionProductRule r where r.campaignId = :campaignId order by r.id")
    List<PromotionProductRule> lockCampaignRules(@Param("campaignId") Long campaignId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<PromotionProductRule> findByIdAndCampaignId(Long id, Long campaignId);

    @Query(
            value =
                    """
            WITH candidates AS (
                SELECT r.id AS rule_id,
                       r.product_id AS product_id,
                       p.name AS product_name,
                       p.price AS regular_price,
                       r.discount_percent AS discount_percent,
                       r.quantity_limit AS quantity_limit,
                       COALESCE(r.used_quantity, 0) AS used_quantity,
                       c.campaign_code AS campaign_code,
                       c.name AS campaign_name,
                       c.start_date AS campaign_start_date,
                       c.end_date AS campaign_end_date,
                       ROW_NUMBER() OVER (
                           PARTITION BY r.product_id
                           ORDER BY r.discount_percent DESC, r.id ASC
                       ) AS offer_rank
                FROM promotion_product_rules r
                JOIN promotion_campaigns c ON c.id = r.campaign_id
                JOIN products p ON p.product_id = r.product_id
                WHERE c.start_date <= :today
                  AND c.end_date >= :today
                  AND p.active = TRUE
                  AND (r.quantity_limit IS NULL OR r.used_quantity < r.quantity_limit)
            )
            SELECT rule_id AS "ruleId",
                   product_id AS "productId",
                   product_name AS "productName",
                   regular_price AS "regularPrice",
                   discount_percent AS "discountPercent",
                   quantity_limit AS "quantityLimit",
                   used_quantity AS "usedQuantity",
                   campaign_code AS "campaignCode",
                   campaign_name AS "campaignName",
                   campaign_start_date AS "campaignStartDate",
                   campaign_end_date AS "campaignEndDate"
            FROM candidates
            WHERE offer_rank = 1
            ORDER BY product_name
            """,
            nativeQuery = true)
    List<CurrentCampaignProductOffer> findCurrentOffers(@Param("today") LocalDate today);

    @Query(
            "select r.campaignId as campaignId, count(r.id) as ruleCount from PromotionProductRule r where r.campaignId in :campaignIds group by r.campaignId")
    List<CampaignRuleCount> countGroupedByCampaignIds(
            @Param("campaignIds") Collection<Long> campaignIds);

    long countByCampaignId(Long campaignId);

    void deleteByCampaignId(Long campaignId);

    interface CurrentCampaignProductOffer {
        Long getRuleId();

        Long getProductId();

        String getProductName();

        java.math.BigDecimal getRegularPrice();

        java.math.BigDecimal getDiscountPercent();

        Integer getQuantityLimit();

        Integer getUsedQuantity();

        String getCampaignCode();

        String getCampaignName();

        LocalDate getCampaignStartDate();

        LocalDate getCampaignEndDate();
    }
}
