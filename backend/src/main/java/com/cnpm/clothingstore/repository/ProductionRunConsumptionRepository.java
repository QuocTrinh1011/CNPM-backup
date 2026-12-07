package com.cnpm.clothingstore.repository;

import com.cnpm.clothingstore.entity.ProductionRunConsumption;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ProductionRunConsumptionRepository
        extends JpaRepository<ProductionRunConsumption, Long> {}
