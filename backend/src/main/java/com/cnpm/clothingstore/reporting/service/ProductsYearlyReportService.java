package com.cnpm.clothingstore.reporting.service;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProductsYearlyReportService {
    private static final ZoneId REPORT_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final String INCOME_AT =
            "CASE WHEN o.payment_method = 'COD' "
                    + "THEN COALESCE(o.cod_collected_at, o.created_at) "
                    + "ELSE COALESCE((SELECT p.updated_at FROM payments p WHERE p.order_id = o.order_id AND p.status = 'PAID'), o.created_at) END";
    private static final String CAPTURED_ORDER =
            "o.status <> 'CANCELLED' AND (o.payment_status = 'PAID' OR "
                    + "(o.payment_method = 'COD' AND o.cod_collected_at IS NOT NULL))";

    private static final String PRODUCT_SALES_SQL =
            """
            SELECT p.product_id, p.name AS product_name,
                   CAST(EXTRACT(YEAR FROM (%s AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER) AS report_year,
                   COALESCE(SUM(i.quantity), 0) AS quantity_sold,
                   COALESCE(SUM(i.quantity * i.unit_price), 0) AS total_revenue
            FROM orders o
            JOIN order_items i ON i.order_id = o.order_id
            JOIN products p ON p.product_id = i.product_id
            WHERE %s
              AND %s >= :fromInclusive
              AND %s < :toExclusive
            GROUP BY p.product_id, p.name, report_year
            ORDER BY p.name, report_year
            """
                    .formatted(INCOME_AT, CAPTURED_ORDER, INCOME_AT, INCOME_AT);

    private final NamedParameterJdbcTemplate db;

    public ProductsYearlyReportService(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    @Transactional(readOnly = true)
    public Report report() {
        int currentYear = LocalDate.now(REPORT_ZONE).getYear();
        List<Integer> years =
                List.of(currentYear - 3, currentYear - 2, currentYear - 1, currentYear);
        Instant fromInclusive =
                LocalDate.of(years.getFirst(), 1, 1).atStartOfDay(REPORT_ZONE).toInstant();
        Instant toExclusive =
                LocalDate.of(currentYear + 1, 1, 1).atStartOfDay(REPORT_ZONE).toInstant();
        Map<String, Object> bounds =
                Map.of(
                        "fromInclusive", Timestamp.from(fromInclusive),
                        "toExclusive", Timestamp.from(toExclusive));

        Map<ProductKey, ProductTotals> totals = new LinkedHashMap<>();
        for (Map<String, Object> row : db.queryForList(PRODUCT_SALES_SQL, bounds)) {
            long productId = number(row.get("product_id"));
            String name = string(row.get("product_name"));
            ProductKey key = new ProductKey(productId, name);
            ProductTotals product =
                    totals.computeIfAbsent(
                            key, ignored -> new ProductTotals(productId, name, years.size()));
            int yearIndex = Math.toIntExact(number(row.get("report_year"))) - years.getFirst();
            if (yearIndex >= 0 && yearIndex < years.size()) {
                product.add(
                        yearIndex,
                        number(row.get("quantity_sold")),
                        decimal(row.get("total_revenue")));
            }
        }
        List<ProductSales> products =
                totals.values().stream()
                        .map(ProductTotals::toReport)
                        .sorted(
                                Comparator.comparing(ProductSales::totalRevenue)
                                        .reversed()
                                        .thenComparing(
                                                Comparator.comparingLong(
                                                                ProductSales::totalQuantity)
                                                        .reversed())
                                        .thenComparing(
                                                row -> row.productName().toLowerCase(Locale.ROOT)))
                        .toList();
        return new Report(currentYear, years, products);
    }

    private static BigDecimal decimal(Object value) {
        if (value instanceof BigDecimal amount) return amount;
        if (value instanceof Number amount) return new BigDecimal(amount.toString());
        return BigDecimal.ZERO;
    }

    private static long number(Object value) {
        return value instanceof Number amount ? amount.longValue() : 0;
    }

    private static String string(Object value) {
        return value == null ? "" : value.toString();
    }

    public record Report(int currentYear, List<Integer> years, List<ProductSales> annualProducts) {}

    public record ProductSales(
            long productId,
            String productName,
            List<Long> yearlyQuantities,
            List<BigDecimal> yearlyRevenue,
            long totalQuantity,
            BigDecimal totalRevenue) {}

    private record ProductKey(long productId, String productName) {}

    private static final class ProductTotals {
        private final long productId;
        private final String productName;
        private final List<Long> yearlyQuantities;
        private final List<BigDecimal> yearlyRevenue;
        private long totalQuantity;
        private BigDecimal totalRevenue = BigDecimal.ZERO;

        private ProductTotals(long productId, String productName, int yearCount) {
            this.productId = productId;
            this.productName = productName;
            this.yearlyQuantities = new ArrayList<>(java.util.Collections.nCopies(yearCount, 0L));
            this.yearlyRevenue =
                    new ArrayList<>(java.util.Collections.nCopies(yearCount, BigDecimal.ZERO));
        }

        private void add(int index, long quantity, BigDecimal revenue) {
            yearlyQuantities.set(index, yearlyQuantities.get(index) + quantity);
            yearlyRevenue.set(index, yearlyRevenue.get(index).add(revenue));
            totalQuantity += quantity;
            totalRevenue = totalRevenue.add(revenue);
        }

        private ProductSales toReport() {
            return new ProductSales(
                    productId,
                    productName,
                    List.copyOf(yearlyQuantities),
                    List.copyOf(yearlyRevenue),
                    totalQuantity,
                    totalRevenue);
        }
    }
}
