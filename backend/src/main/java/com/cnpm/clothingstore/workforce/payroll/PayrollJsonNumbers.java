package com.cnpm.clothingstore.workforce.payroll;

import com.fasterxml.jackson.databind.JsonNode;
import com.cnpm.clothingstore.workforce.dto.hr.PayrollDtos.*;
import com.cnpm.clothingstore.entity.*;
import com.cnpm.clothingstore.repository.*;
import java.math.BigDecimal;
import java.util.*;

public final class PayrollJsonNumbers {
    private static final BigDecimal ZERO = BigDecimal.ZERO;

    public static BigDecimal decimal(JsonNode node, String field) {
        JsonNode value = node == null ? null : node.get(field);
        if (value == null || !(value.isNumber() || value.isTextual()))
            throw new IllegalArgumentException(field + " must be numeric");
        try {
            return value.isNumber() ? value.decimalValue() : new BigDecimal(value.asText());
        } catch (NumberFormatException invalid) {
            throw new IllegalArgumentException(field + " must be numeric");
        }
    }

    public static BigDecimal decimalOrZero(JsonNode node, String field) {
        JsonNode value = node == null ? null : node.get(field);
        return value == null || value.isNull() ? ZERO : decimal(node, field);
    }

    public static BigDecimal decimalOrDefault(JsonNode node, String field, BigDecimal fallback) {
        JsonNode value = node == null ? null : node.get(field);
        return value == null || value.isNull() ? fallback : decimal(node, field);
    }
}
