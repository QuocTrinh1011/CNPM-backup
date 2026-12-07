package com.cnpm.clothingstore.repository;

import com.cnpm.clothingstore.entity.PromotionProductPreset;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface PromotionProductPresetRepository
        extends JpaRepository<PromotionProductPreset, Long> {
    List<PromotionProductPreset> findAllByOrderByIdDesc();

    Optional<PromotionProductPreset> findByProductId(Long productId);
}
