package com.cnpm.clothingstore.service;

import com.cnpm.clothingstore.exception.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;

@Service
public class ManagerReportsService {
    static final ZoneId REPORT_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final String INCOME_AT = "CASE WHEN o.payment_method = 'COD' "
            + "THEN COALESCE(o.cod_collected_at, o.created_at) ELSE o.created_at END";
    private static final String CAPTURED_ORDER = "o.status <> 'CANCELLED' AND "
            + "(o.payment_status = 'PAID' OR "
            + "(o.payment_method = 'COD' AND o.cod_collected_at IS NOT NULL))";
    private static final String UNKNOWN_EMPLOYEE = "Hệ thống / Không xác định";
    private final NamedParameterJdbcTemplate db;

    public ManagerReportsService(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    static PeriodWindow periodWindow(Integer requestedYear, Integer month, Clock clock) {
        return periodWindow(requestedYear, null, month, clock);
    }

    static PeriodWindow periodWindow(Integer requestedYear, Integer quarter, Integer month, Clock clock) {
        int year = requestedYear == null
                ? clock.instant().atZone(REPORT_ZONE).getYear()
                : requestedYear;
        if (year < 1900 || year > 9999
                || quarter != null && (quarter < 1 || quarter > 4)
                || month != null && (month < 1 || month > 12)
                || quarter != null && month != null) {
            throw invalidPeriod();
        }

        LocalDate startDate = month != null
                ? YearMonth.of(year, month).atDay(1)
                : quarter != null
                ? LocalDate.of(year, (quarter - 1) * 3 + 1, 1)
                : LocalDate.of(year, 1, 1);
        LocalDate endDate = month != null
                ? startDate.plusMonths(1)
                : quarter != null
                ? startDate.plusMonths(3)
                : startDate.plusYears(1);
        return new PeriodWindow(year, quarter, month, startDate.atStartOfDay(REPORT_ZONE).toInstant(),
                endDate.atStartOfDay(REPORT_ZONE).toInstant());
    }

    static List<TrendBucket> trendBuckets(int year, Integer month) {
        return trendBuckets(year, null, month);
    }

    static List<TrendBucket> trendBuckets(int year, Integer quarter, Integer month) {
        if (year < 1900 || year > 9999 || quarter != null && (quarter < 1 || quarter > 4)
                || month != null && (month < 1 || month > 12) || quarter != null && month != null) {
            throw invalidPeriod();
        }
        int count = month != null ? YearMonth.of(year, month).lengthOfMonth() : quarter != null ? 3 : 12;
        List<TrendBucket> buckets = new ArrayList<>(count);
        for (int value = 1; value <= count; value++) {
            String label = month == null
                    ? "Tháng " + (quarter == null ? value : (quarter - 1) * 3 + value)
                    : String.format(Locale.ROOT, "%02d/%02d", value, month);
            buckets.add(new TrendBucket(label, BigDecimal.ZERO, BigDecimal.ZERO));
        }
        return buckets;
    }

    public ReportView report(Integer requestedYear, Integer month) {
        PeriodWindow window = periodWindow(requestedYear, null, month, Clock.system(REPORT_ZONE));
        ReportContent content = reportContent(window);
        return new ReportView(window.year(), window.month(), content.availableYears(), content.summary(),
                content.trend(), content.topProducts(), content.topCustomers(), content.employeeActivities());
    }

    public AdminReportView adminReport(Integer requestedYear, Integer quarter, Integer month) {
        PeriodWindow window = periodWindow(requestedYear, quarter, month, Clock.system(REPORT_ZONE));
        ReportContent content = reportContent(window);
        return new AdminReportView(window.year(), window.quarter(), window.month(), content.availableYears(),
                content.summary(), content.trend(), content.topProducts(), content.topCustomers(),
                content.employeeActivities());
    }

    public AdminQuarterlyReport adminQuarterlyReport(Integer requestedYear) {
        PeriodWindow window = periodWindow(requestedYear, null, null, Clock.system(REPORT_ZONE));
        Map<String, Object> args = periodArgs(window);
        return new AdminQuarterlyReport(window.year(), quarterlyProducts(args), quarterlyEmployeeActivities(args));
    }

    public AdminMatrixReport adminMatrixReport(String requestedMode, Integer requestedYear) {
        String mode = requestedMode == null ? "quarter" : requestedMode.trim().toLowerCase(Locale.ROOT);
        if (!Set.of("quarter", "year", "month").contains(mode)) {
            throw invalidPeriod();
        }
        int year = requestedYear == null
                ? Clock.system(REPORT_ZONE).instant().atZone(REPORT_ZONE).getYear()
                : requestedYear;
        if (year < 1900 || year > 9999) {
            throw invalidPeriod();
        }

        List<Integer> bucketKeys;
        List<String> columns;
        LocalDate startDate;
        LocalDate endDate;
        String datePart;
        if ("year".equals(mode)) {
            int fromYear = year - 3;
            bucketKeys = List.of(fromYear, fromYear + 1, fromYear + 2, year);
            columns = bucketKeys.stream().map(String::valueOf).toList();
            startDate = LocalDate.of(fromYear, 1, 1);
            endDate = LocalDate.of(year + 1, 1, 1);
            datePart = "YEAR";
        } else if ("month".equals(mode)) {
            bucketKeys = java.util.stream.IntStream.rangeClosed(1, 12).boxed().toList();
            columns = bucketKeys.stream().map(m -> "T" + m).toList();
            startDate = LocalDate.of(year, 1, 1);
            endDate = LocalDate.of(year + 1, 1, 1);
            datePart = "MONTH";
        } else {
            bucketKeys = List.of(1, 2, 3, 4);
            columns = List.of("Q1", "Q2", "Q3", "Q4");
            startDate = LocalDate.of(year, 1, 1);
            endDate = LocalDate.of(year + 1, 1, 1);
            datePart = "QUARTER";
        }

        Map<String, Object> args = new LinkedHashMap<>();
        args.put("from", Timestamp.from(startDate.atStartOfDay(REPORT_ZONE).toInstant()));
        args.put("to", Timestamp.from(endDate.atStartOfDay(REPORT_ZONE).toInstant()));

        String incomeBucket = "CAST(EXTRACT(" + datePart + " FROM (" + INCOME_AT + " AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String expenseBucket = "CAST(EXTRACT(" + datePart + " FROM (r.received_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String incomeAmount = "CASE WHEN o.payment_method = 'COD' THEN COALESCE(o.cod_collected_amount, o.total_amount) ELSE o.total_amount END";

        Map<Integer, BigDecimal> incomeByBucket = aggregates("SELECT " + incomeBucket + " AS bucket, "
                + "COALESCE(SUM(" + incomeAmount + "), 0) AS amount FROM orders o WHERE " + CAPTURED_ORDER
                + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to GROUP BY bucket", args);
        Map<Integer, BigDecimal> expenseByBucket = aggregates("SELECT " + expenseBucket + " AS bucket, "
                + "COALESCE(SUM(r.total_cost), 0) AS amount FROM ("
                + "SELECT received_at, total_cost FROM stock_receipts "
                + "UNION ALL SELECT received_at, total_cost FROM raw_material_receipts"
                + ") r WHERE r.received_at >= :from AND r.received_at < :to GROUP BY bucket", args);

        List<BigDecimal> incomes = new ArrayList<>(bucketKeys.size());
        List<BigDecimal> expenses = new ArrayList<>(bucketKeys.size());
        List<BigDecimal> profits = new ArrayList<>(bucketKeys.size());
        BigDecimal totalIncome = BigDecimal.ZERO;
        BigDecimal totalExpense = BigDecimal.ZERO;
        for (int key : bucketKeys) {
            BigDecimal inc = incomeByBucket.getOrDefault(key, BigDecimal.ZERO);
            BigDecimal exp = expenseByBucket.getOrDefault(key, BigDecimal.ZERO);
            incomes.add(inc);
            expenses.add(exp);
            profits.add(inc.subtract(exp));
            totalIncome = totalIncome.add(inc);
            totalExpense = totalExpense.add(exp);
        }
        FinanceMatrix finance = new FinanceMatrix(incomes, expenses, profits, totalIncome, totalExpense, totalIncome.subtract(totalExpense));

        List<MatrixRow> products = matrixProducts(bucketKeys, incomeBucket, args);
        List<MatrixRow> employees = matrixEmployees(bucketKeys, expenseBucket, args);
        return new AdminMatrixReport(mode, year, columns, availableYears(year), finance, products, employees);
    }

    private List<MatrixRow> matrixProducts(List<Integer> bucketKeys, String bucketExpr, Map<String, Object> args) {
        String sql = "SELECT p.product_id, p.name AS product_name, c.name AS category_name, " + bucketExpr + " AS bucket, "
                + "COALESCE(SUM(i.quantity), 0) AS qty, COALESCE(SUM(i.quantity * i.unit_price), 0) AS amount "
                + "FROM orders o JOIN order_items i ON i.order_id = o.order_id "
                + "JOIN products p ON p.product_id = i.product_id "
                + "JOIN categories c ON c.category_id = p.category_id "
                + "WHERE " + CAPTURED_ORDER + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to "
                + "GROUP BY p.product_id, p.name, c.name, bucket ORDER BY p.name ASC";
        Map<Long, MatrixAccumulator> grouped = new LinkedHashMap<>();
        for (Map<String, Object> row : db.queryForList(sql, args)) {
            long id = number(row.get("product_id"));
            MatrixAccumulator acc = grouped.computeIfAbsent(id, k -> new MatrixAccumulator(
                    id, string(row.get("product_name")), string(row.get("category_name"))));
            int bucket = Math.toIntExact(number(row.get("bucket")));
            acc.add(bucket, decimal(row.get("amount")), number(row.get("qty")));
        }
        return grouped.values().stream()
                .map(acc -> acc.toRow(bucketKeys))
                .sorted(Comparator.comparing(MatrixRow::totalAmount).reversed().thenComparing(MatrixRow::name, String.CASE_INSENSITIVE_ORDER))
                .toList();
    }

    private List<MatrixRow> matrixEmployees(List<Integer> bucketKeys, String bucketExpr, Map<String, Object> args) {
        String creatorId = "CASE WHEN u.customer_id IS NULL THEN NULL ELSE r.created_by END";
        String fullName = "CASE WHEN u.customer_id IS NULL THEN '" + UNKNOWN_EMPLOYEE + "' ELSE u.full_name END";
        String email = "CASE WHEN u.customer_id IS NULL THEN NULL ELSE u.email END";
        String sql = "SELECT " + creatorId + " AS employee_id, " + fullName + " AS full_name, " + email + " AS email, "
                + bucketExpr + " AS bucket, COUNT(*) AS cnt, COALESCE(SUM(r.total_cost), 0) AS amount "
                + "FROM (SELECT created_by, received_at, total_cost FROM stock_receipts "
                + "UNION ALL SELECT created_by, received_at, total_cost FROM raw_material_receipts) r "
                + "LEFT JOIN customers u ON u.customer_id = r.created_by "
                + "WHERE r.received_at >= :from AND r.received_at < :to "
                + "GROUP BY " + creatorId + ", " + fullName + ", " + email + ", bucket ORDER BY full_name ASC";
        Map<String, MatrixAccumulator> grouped = new LinkedHashMap<>();
        for (Map<String, Object> row : db.queryForList(sql, args)) {
            Long id = nullableNumber(row.get("employee_id"));
            String name = string(row.get("full_name"));
            String key = id == null ? "unknown:" + name : String.valueOf(id);
            MatrixAccumulator acc = grouped.computeIfAbsent(key, k -> new MatrixAccumulator(id, name, string(row.get("email"))));
            int bucket = Math.toIntExact(number(row.get("bucket")));
            acc.add(bucket, decimal(row.get("amount")), number(row.get("cnt")));
        }
        return grouped.values().stream()
                .map(acc -> acc.toRow(bucketKeys))
                .sorted(Comparator.comparing(MatrixRow::totalAmount).reversed().thenComparing(MatrixRow::name, String.CASE_INSENSITIVE_ORDER))
                .toList();
    }

    private static final class MatrixAccumulator {
        final Long id;
        final String name;
        final String subLabel;
        final Map<Integer, BigDecimal> amounts = new HashMap<>();
        final Map<Integer, Long> counts = new HashMap<>();

        MatrixAccumulator(Long id, String name, String subLabel) {
            this.id = id;
            this.name = name;
            this.subLabel = subLabel;
        }

        void add(int bucket, BigDecimal amount, long count) {
            amounts.merge(bucket, amount, BigDecimal::add);
            counts.merge(bucket, count, Long::sum);
        }

        MatrixRow toRow(List<Integer> bucketKeys) {
            List<BigDecimal> rowAmounts = new ArrayList<>(bucketKeys.size());
            List<Long> rowCounts = new ArrayList<>(bucketKeys.size());
            BigDecimal totalAmount = BigDecimal.ZERO;
            long totalCount = 0;
            for (int key : bucketKeys) {
                BigDecimal amount = amounts.getOrDefault(key, BigDecimal.ZERO);
                long count = counts.getOrDefault(key, 0L);
                rowAmounts.add(amount);
                rowCounts.add(count);
                totalAmount = totalAmount.add(amount);
                totalCount += count;
            }
            return new MatrixRow(id, name, subLabel, rowAmounts, rowCounts, totalAmount, totalCount);
        }
    }

    public ProductQuarterlyMatrix productQuarterlyMatrix(long productId) {
        String yearExpr = "CAST(EXTRACT(YEAR FROM (" + INCOME_AT + " AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String quarterExpr = "CAST(EXTRACT(QUARTER FROM (" + INCOME_AT + " AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String sql = "SELECT " + yearExpr + " AS report_year, " + quarterExpr + " AS report_quarter, "
                + "COALESCE(SUM(i.quantity), 0) AS quantity_sold, "
                + "COALESCE(SUM(i.quantity * i.unit_price), 0) AS total_revenue "
                + "FROM orders o JOIN order_items i ON i.order_id = o.order_id "
                + "WHERE " + CAPTURED_ORDER + " AND i.product_id = :productId "
                + "GROUP BY report_year, report_quarter "
                + "ORDER BY report_year ASC, report_quarter ASC";
        List<ProductQuarterCell> cells = db.queryForList(sql, Map.of("productId", productId)).stream()
                .map(row -> new ProductQuarterCell(
                        Math.toIntExact(number(row.get("report_year"))),
                        Math.toIntExact(number(row.get("report_quarter"))),
                        number(row.get("quantity_sold")),
                        decimal(row.get("total_revenue"))))
                .toList();
        return new ProductQuarterlyMatrix(productId, cells);
    }

    private ReportContent reportContent(PeriodWindow window) {
        Map<String, Object> args = periodArgs(window);
        Summary summary = summary(args);
        List<Integer> availableYears = availableYears(window.year());
        List<TrendBucket> trend = trend(window, args);
        List<ProductVariant> topProducts = topProducts(args);
        List<CustomerSpend> topCustomers = topCustomers(args);
        List<EmployeeActivity> employeeActivities = employeeActivities(args);
        return new ReportContent(availableYears, summary, trend, topProducts, topCustomers, employeeActivities);
    }

    private Summary summary(Map<String, Object> args) {
        String incomeAmount = "CASE WHEN o.payment_method = 'COD' "
                + "THEN COALESCE(o.cod_collected_amount, o.total_amount) ELSE o.total_amount END";
        Map<String, Object> income = db.queryForMap("SELECT COALESCE(SUM(" + incomeAmount + "), 0) AS amount, "
                + "COUNT(*) AS transaction_count FROM orders o WHERE " + CAPTURED_ORDER
                + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to", args);
        Map<String, Object> expenses = db.queryForMap("SELECT COALESCE(SUM(r.total_cost), 0) AS amount, "
                + "COUNT(*) FILTER (WHERE r.source = 'stock') AS stock_receipt_count, "
                + "COUNT(*) FILTER (WHERE r.source = 'raw_material') AS raw_material_receipt_count "
                + "FROM (SELECT received_at, total_cost, 'stock'::text AS source FROM stock_receipts "
                + "UNION ALL SELECT received_at, total_cost, 'raw_material'::text AS source FROM raw_material_receipts) r "
                + "WHERE r.received_at >= :from AND r.received_at < :to", args);
        BigDecimal totalIncome = decimal(income.get("amount"));
        BigDecimal totalExpense = decimal(expenses.get("amount"));
        return new Summary(totalIncome, totalExpense, totalIncome.subtract(totalExpense),
                number(income.get("transaction_count")), number(expenses.get("stock_receipt_count")),
                number(expenses.get("raw_material_receipt_count")));
    }

    private List<Integer> availableYears(int currentYear) {
        String orderYear = "CAST(EXTRACT(YEAR FROM (" + INCOME_AT
                + " AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String receiptYear = "CAST(EXTRACT(YEAR FROM (r.received_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String rawMaterialReceiptYear = "CAST(EXTRACT(YEAR FROM (r.received_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        List<Map<String, Object>> rows = db.queryForList("SELECT report_year FROM (SELECT " + orderYear
                + " AS report_year FROM orders o WHERE " + CAPTURED_ORDER + " UNION SELECT " + receiptYear
                + " AS report_year FROM stock_receipts r UNION SELECT " + rawMaterialReceiptYear
                + " AS report_year FROM raw_material_receipts r) years ORDER BY report_year DESC", Map.of());
        TreeSet<Integer> sorted = new TreeSet<>(Comparator.reverseOrder());
        for (Map<String, Object> row : rows) sorted.add(Math.toIntExact(number(row.get("report_year"))));
        sorted.add(currentYear);
        List<Integer> result = new ArrayList<>(sorted);
        result.remove(Integer.valueOf(currentYear));
        result.add(0, currentYear);
        return result;
    }

    private List<TrendBucket> trend(PeriodWindow window, Map<String, Object> args) {
        String part = window.month() == null ? "MONTH" : "DAY";
        String incomeBucket = "CAST(EXTRACT(" + part + " FROM (" + INCOME_AT
                + " AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String expenseBucket = "CAST(EXTRACT(" + part + " FROM (r.received_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String incomeAmount = "CASE WHEN o.payment_method = 'COD' "
                + "THEN COALESCE(o.cod_collected_amount, o.total_amount) ELSE o.total_amount END";
        Map<Integer, BigDecimal> income = aggregates("SELECT " + incomeBucket + " AS bucket, "
                + "COALESCE(SUM(" + incomeAmount + "), 0) AS amount FROM orders o WHERE " + CAPTURED_ORDER
                + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to GROUP BY bucket", args);
        Map<Integer, BigDecimal> expense = aggregates("SELECT " + expenseBucket + " AS bucket, "
                + "COALESCE(SUM(r.total_cost), 0) AS amount FROM (SELECT received_at, total_cost FROM stock_receipts "
                + "UNION ALL SELECT received_at, total_cost FROM raw_material_receipts) r "
                + "WHERE r.received_at >= :from AND r.received_at < :to GROUP BY bucket", args);

        List<TrendBucket> result = new ArrayList<>();
        List<TrendBucket> emptyBuckets = trendBuckets(window.year(), window.quarter(), window.month());
        for (int index = 0; index < emptyBuckets.size(); index++) {
            int bucket = window.month() != null ? index + 1
                    : window.quarter() == null ? index + 1 : (window.quarter() - 1) * 3 + index + 1;
            TrendBucket empty = emptyBuckets.get(index);
            result.add(new TrendBucket(empty.label(), income.getOrDefault(bucket, BigDecimal.ZERO),
                    expense.getOrDefault(bucket, BigDecimal.ZERO)));
        }
        return result;
    }

    private Map<Integer, BigDecimal> aggregates(String sql, Map<String, Object> args) {
        Map<Integer, BigDecimal> values = new HashMap<>();
        for (Map<String, Object> row : db.queryForList(sql, args)) {
            values.put(Math.toIntExact(number(row.get("bucket"))), decimal(row.get("amount")));
        }
        return values;
    }

    private List<ProductVariant> topProducts(Map<String, Object> args) {
        String sql = "SELECT p.product_id, p.name AS product_name, c.name AS category_name, i.color, i.size, "
                + "COALESCE(SUM(i.quantity), 0) AS quantity_sold, "
                + "COALESCE(SUM(i.quantity * i.unit_price), 0) AS total_revenue "
                + "FROM orders o JOIN order_items i ON i.order_id = o.order_id "
                + "JOIN products p ON p.product_id = i.product_id "
                + "JOIN categories c ON c.category_id = p.category_id WHERE " + CAPTURED_ORDER
                + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to "
                + "GROUP BY p.product_id, p.name, c.name, i.color, i.size "
                + "ORDER BY total_revenue DESC, quantity_sold DESC, p.product_id ASC LIMIT 10";
        return db.queryForList(sql, args).stream().map(row -> new ProductVariant(number(row.get("product_id")),
                string(row.get("product_name")), string(row.get("category_name")), string(row.get("color")),
                string(row.get("size")), number(row.get("quantity_sold")), decimal(row.get("total_revenue")))).toList();
    }

    private List<CustomerSpend> topCustomers(Map<String, Object> args) {
        String sql = "SELECT c.customer_id, c.full_name, c.email, COUNT(*) AS order_count, "
                + "COALESCE(SUM(o.total_amount), 0) AS total_spent FROM orders o "
                + "JOIN customers c ON c.customer_id = o.customer_id WHERE " + CAPTURED_ORDER
                + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to "
                + "GROUP BY c.customer_id, c.full_name, c.email "
                + "ORDER BY total_spent DESC, order_count DESC, c.customer_id ASC LIMIT 10";
        return db.queryForList(sql, args).stream().map(row -> new CustomerSpend(number(row.get("customer_id")),
                string(row.get("full_name")), string(row.get("email")), number(row.get("order_count")),
                decimal(row.get("total_spent")))).toList();
    }

    private List<EmployeeActivity> employeeActivities(Map<String, Object> args) {
        String creatorId = "CASE WHEN u.customer_id IS NULL THEN NULL ELSE r.created_by END";
        String fullName = "CASE WHEN u.customer_id IS NULL THEN '" + UNKNOWN_EMPLOYEE + "' ELSE u.full_name END";
        String email = "CASE WHEN u.customer_id IS NULL THEN NULL ELSE u.email END";
        String sql = "SELECT " + creatorId + " AS employee_id, " + fullName + " AS full_name, " + email
                + " AS email, COUNT(*) AS receipt_count, COALESCE(SUM(r.total_cost), 0) AS total_receipt_cost "
                + "FROM stock_receipts r LEFT JOIN customers u ON u.customer_id = r.created_by "
                + "WHERE r.received_at >= :from AND r.received_at < :to GROUP BY " + creatorId + ", " + fullName
                + ", " + email + " ORDER BY total_receipt_cost DESC, receipt_count DESC, full_name ASC";
        return db.queryForList(sql, args).stream().map(row -> new EmployeeActivity(nullableNumber(row.get("employee_id")),
                string(row.get("full_name")), string(row.get("email")), number(row.get("receipt_count")),
                decimal(row.get("total_receipt_cost")))).toList();
    }

    private List<QuarterlyProductActivity> quarterlyProducts(Map<String, Object> args) {
        String quarter = "CAST(EXTRACT(QUARTER FROM (" + INCOME_AT
                + " AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String sql = "SELECT p.product_id, p.name AS product_name, c.name AS category_name, " + quarter
                + " AS report_quarter, COALESCE(SUM(i.quantity), 0) AS quantity_sold, "
                + "COALESCE(SUM(i.quantity * i.unit_price), 0) AS total_revenue "
                + "FROM orders o JOIN order_items i ON i.order_id = o.order_id "
                + "JOIN products p ON p.product_id = i.product_id "
                + "JOIN categories c ON c.category_id = p.category_id WHERE " + CAPTURED_ORDER
                + " AND " + INCOME_AT + " >= :from AND " + INCOME_AT + " < :to "
                + "GROUP BY p.product_id, p.name, c.name, report_quarter "
                + "ORDER BY p.name ASC, report_quarter ASC";
        return db.queryForList(sql, args).stream().map(row -> new QuarterlyProductActivity(
                number(row.get("product_id")), string(row.get("product_name")), string(row.get("category_name")),
                Math.toIntExact(number(row.get("report_quarter"))), number(row.get("quantity_sold")),
                decimal(row.get("total_revenue")))).toList();
    }

    private List<QuarterlyEmployeeActivity> quarterlyEmployeeActivities(Map<String, Object> args) {
        String creatorId = "CASE WHEN u.customer_id IS NULL THEN NULL ELSE r.created_by END";
        String fullName = "CASE WHEN u.customer_id IS NULL THEN '" + UNKNOWN_EMPLOYEE + "' ELSE u.full_name END";
        String email = "CASE WHEN u.customer_id IS NULL THEN NULL ELSE u.email END";
        String quarter = "CAST(EXTRACT(QUARTER FROM (r.received_at AT TIME ZONE 'Asia/Ho_Chi_Minh')) AS INTEGER)";
        String sql = "SELECT " + creatorId + " AS employee_id, " + fullName + " AS full_name, " + email
                + " AS email, " + quarter + " AS report_quarter, COUNT(*) AS receipt_count, "
                + "COALESCE(SUM(r.total_cost), 0) AS total_receipt_cost "
                + "FROM stock_receipts r LEFT JOIN customers u ON u.customer_id = r.created_by "
                + "WHERE r.received_at >= :from AND r.received_at < :to "
                + "GROUP BY " + creatorId + ", " + fullName + ", " + email + ", report_quarter "
                + "ORDER BY full_name ASC, report_quarter ASC";
        return db.queryForList(sql, args).stream().map(row -> new QuarterlyEmployeeActivity(
                nullableNumber(row.get("employee_id")), string(row.get("full_name")), string(row.get("email")),
                Math.toIntExact(number(row.get("report_quarter"))), number(row.get("receipt_count")),
                decimal(row.get("total_receipt_cost")))).toList();
    }

    private static Map<String, Object> periodArgs(PeriodWindow window) {
        Map<String, Object> args = new LinkedHashMap<>();
        args.put("from", Timestamp.from(window.fromInclusive()));
        args.put("to", Timestamp.from(window.toExclusive()));
        return args;
    }

    private static BigDecimal decimal(Object value) {
        if (value instanceof BigDecimal decimal) return decimal;
        if (value instanceof Number number) return new BigDecimal(number.toString());
        return BigDecimal.ZERO;
    }

    private static long number(Object value) {
        if (value instanceof Number number) return number.longValue();
        return 0;
    }

    private static Long nullableNumber(Object value) {
        return value instanceof Number number ? number.longValue() : null;
    }

    private static String string(Object value) {
        return value == null ? null : value.toString();
    }

    private static ApiException invalidPeriod() {
        return new ApiException(HttpStatus.BAD_REQUEST, "INVALID_REPORT_PERIOD", "Năm, quý hoặc tháng báo cáo không hợp lệ.");
    }

    record PeriodWindow(int year, Integer quarter, Integer month, Instant fromInclusive, Instant toExclusive) {}

    public record Summary(BigDecimal totalIncome, BigDecimal totalExpense, BigDecimal netBalance,
                          long paidOrdersCount, long stockReceiptsCount, long rawMaterialReceiptsCount) {}

    public record TrendBucket(String label, BigDecimal income, BigDecimal expense) {}

    public record ProductVariant(Long productId, String productName, String categoryName, String color, String size,
                                 long quantitySold, BigDecimal totalRevenue) {}

    public record CustomerSpend(Long customerId, String fullName, String email, long orderCount,
                                BigDecimal totalSpent) {}

    public record EmployeeActivity(Long employeeId, String fullName, String email, long receiptCount,
                                   BigDecimal totalReceiptCost) {}

    public record QuarterlyProductActivity(long productId, String productName, String categoryName, int quarter,
                                          long quantitySold, BigDecimal totalRevenue) {}

    public record QuarterlyEmployeeActivity(Long employeeId, String fullName, String email, int quarter,
                                            long receiptCount, BigDecimal totalReceiptCost) {}

    public record AdminQuarterlyReport(int year, List<QuarterlyProductActivity> products,
                                       List<QuarterlyEmployeeActivity> employeeActivities) {}

    public record FinanceMatrix(List<BigDecimal> income, List<BigDecimal> expense, List<BigDecimal> profit,
                                BigDecimal totalIncome, BigDecimal totalExpense, BigDecimal totalProfit) {}

    public record MatrixRow(Long id, String name, String subLabel, List<BigDecimal> amounts, List<Long> counts,
                            BigDecimal totalAmount, long totalCount) {}

    public record AdminMatrixReport(String mode, int year, List<String> columns, List<Integer> availableYears,
                                    FinanceMatrix finance, List<MatrixRow> products, List<MatrixRow> employees) {}

    public record ProductQuarterCell(int year, int quarter, long quantitySold, BigDecimal totalRevenue) {}

    public record ProductQuarterlyMatrix(long productId, List<ProductQuarterCell> cells) {}

    public record ReportView(int year, Integer month, List<Integer> availableYears, Summary summary,
                             List<TrendBucket> trend, List<ProductVariant> topProducts,
                             List<CustomerSpend> topCustomers, List<EmployeeActivity> employeeActivities) {}

    public record AdminReportView(int year, Integer quarter, Integer month, List<Integer> availableYears,
                                  Summary summary, List<TrendBucket> trend, List<ProductVariant> topProducts,
                                  List<CustomerSpend> topCustomers, List<EmployeeActivity> employeeActivities) {}

    private record ReportContent(List<Integer> availableYears, Summary summary, List<TrendBucket> trend,
                                 List<ProductVariant> topProducts, List<CustomerSpend> topCustomers,
                                 List<EmployeeActivity> employeeActivities) {}
}
