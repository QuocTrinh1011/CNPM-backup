package com.cnpm.clothingstore.repository;

import com.cnpm.clothingstore.entity.PromotionInvoicePreset;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface PromotionInvoicePresetRepository
        extends JpaRepository<PromotionInvoicePreset, Long> {
    List<PromotionInvoicePreset> findAllByOrderByMinimumInvoiceAmountAscIdAsc();
}
