import React, { useEffect, useMemo, useState } from 'react';
import { adminApi, adminEndpoints } from '../../../api/manager-api';
import { ListError, PanelLoading, PanelTitle, Table } from '../ManagerComponents';
import { currentYear, monthNames, money } from './employeeWorkspaceUtils';
import { payrollRulesJson } from './payrollRulePresets';
import { useApiData } from './useApiData';

const PERIOD_STATUS_LABELS = {
  DRAFT: 'Bản nháp',
  REVIEWED: 'Đã duyệt',
  PUBLISHED: 'Đã công bố',
};

const WEEKDAY_OPTIONS = [
  [1, 'T2'],
  [2, 'T3'],
  [3, 'T4'],
  [4, 'T5'],
  [5, 'T6'],
  [6, 'T7'],
  [7, 'CN'],
];

const DEFAULT_RULES = JSON.parse(payrollRulesJson());

function safeParseObject(raw, fallback = null) {
  try {
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : fallback;
  } catch {
    return fallback;
  }
}

function toPercent(rate) {
  const numeric = Number(rate);
  return Number.isFinite(numeric) ? Math.round(numeric * 10000) / 100 : '';
}

function fromPercent(percentValue) {
  const numeric = Number(percentValue);
  return Number.isFinite(numeric) ? Math.round(numeric * 100) / 10000 : 0;
}

export function EmployeePayrollPage({ hr = false }) {
  const year = currentYear();
  const [month, setMonth] = useState(new Date().getMonth() + 1);
  const [reload, setReload] = useState(0);
  const [notice, setNotice] = useState('');
  const [printTarget, setPrintTarget] = useState(null);
  const [standardDays, setStandardDays] = useState('22');
  const [dependentCountsJson, setDependentCountsJson] = useState('{}');
  const [selectedDependentEmployee, setSelectedDependentEmployee] = useState('');
  const [selectedDependentCount, setSelectedDependentCount] = useState('1');
  const [rulesFrom, setRulesFrom] = useState(`${currentYear()}-01-01`);
  const [rulesJson, setRulesJson] = useState(payrollRulesJson);
  const [holidayInput, setHolidayInput] = useState('');

  const parsedRules = useMemo(() => safeParseObject(rulesJson, null), [rulesJson]);
  const rules = parsedRules || DEFAULT_RULES;
  const dependentCounts = useMemo(
    () => safeParseObject(dependentCountsJson, {}),
    [dependentCountsJson],
  );

  const path = hr ? adminEndpoints.payrollPeriod(year, month) : adminEndpoints.myPayslips(year);
  const { data, error, loading } = useApiData(path, reload);
  const periods = useApiData(hr ? adminEndpoints.payrollPeriods({ year }) : null, reload);
  const directory = useApiData(
    hr ? adminEndpoints.employees({ status: 'ALL', page: 0, size: 100 }) : null,
    reload,
  );
  const settingPath = adminEndpoints.payrollSettings({
    asOf: `${year}-${String(month).padStart(2, '0')}-01`,
  });
  const setting = useApiData(hr ? settingPath : null, reload);

  const employees = useMemo(
    () => (directory.data?.content || []).filter((employee) => !employee.archived),
    [directory.data],
  );

  useEffect(() => {
    if (setting.data?.settingValue)
      setRulesJson(JSON.stringify(setting.data.settingValue, null, 2));
  }, [setting.data]);
  useEffect(() => {
    const finishPrint = () => setPrintTarget(null);
    window.addEventListener('afterprint', finishPrint);
    return () => window.removeEventListener('afterprint', finishPrint);
  }, []);

  const updateRules = (updater) => {
    const base = safeParseObject(rulesJson, DEFAULT_RULES);
    const next = typeof updater === 'function' ? updater(base) : { ...base, ...updater };
    setRulesJson(JSON.stringify(next, null, 2));
  };

  const toggleWeekday = (day) => {
    updateRules((current) => {
      const list = Array.isArray(current.workingWeekdays) ? current.workingWeekdays : [];
      const exists = list.includes(day);
      const next = exists
        ? list.filter((item) => item !== day)
        : [...list, day].sort((a, b) => a - b);
      return { ...current, workingWeekdays: next };
    });
  };

  const addHoliday = () => {
    if (!holidayInput) return;
    updateRules((current) => {
      const list = Array.isArray(current.publicHolidays) ? current.publicHolidays : [];
      if (list.includes(holidayInput)) return current;
      return { ...current, publicHolidays: [...list, holidayInput].sort() };
    });
    setHolidayInput('');
  };

  const removeHoliday = (targetDate) => {
    updateRules((current) => ({
      ...current,
      publicHolidays: (Array.isArray(current.publicHolidays) ? current.publicHolidays : []).filter(
        (item) => item !== targetDate,
      ),
    }));
  };

  const updateBracket = (index, field, value) => {
    updateRules((current) => {
      const brackets = Array.isArray(current.taxBrackets) ? [...current.taxBrackets] : [];
      const row = { ...(brackets[index] || { lowerBound: 0, upperBound: null, rate: 0 }) };
      if (field === 'rate') row.rate = fromPercent(value);
      else if (field === 'upperBound') row.upperBound = value === '' ? null : Number(value);
      else row[field] = Number(value) || 0;
      brackets[index] = row;
      return { ...current, taxBrackets: brackets };
    });
  };

  const addBracket = () => {
    updateRules((current) => {
      const brackets = Array.isArray(current.taxBrackets) ? [...current.taxBrackets] : [];
      const lastUpper = brackets.length ? (brackets[brackets.length - 1].upperBound ?? 0) : 0;
      return {
        ...current,
        taxBrackets: [...brackets, { lowerBound: lastUpper, upperBound: null, rate: 0.05 }],
      };
    });
  };

  const removeBracket = (index) => {
    updateRules((current) => ({
      ...current,
      taxBrackets: (Array.isArray(current.taxBrackets) ? current.taxBrackets : []).filter(
        (_, idx) => idx !== index,
      ),
    }));
  };

  const upsertDependent = () => {
    const key = String(selectedDependentEmployee || '').trim();
    if (!key) return;
    const count = Math.max(0, Math.floor(Number(selectedDependentCount) || 0));
    const next = { ...dependentCounts };
    if (count === 0) delete next[key];
    else next[key] = count;
    setDependentCountsJson(JSON.stringify(next));
    setSelectedDependentEmployee('');
    setSelectedDependentCount('1');
  };

  const updateDependentCount = (employeeKey, rawCount) => {
    const count = Math.max(0, Math.floor(Number(rawCount) || 0));
    const next = { ...dependentCounts };
    if (count === 0) delete next[employeeKey];
    else next[employeeKey] = count;
    setDependentCountsJson(JSON.stringify(next));
  };

  const printPayslip = (target) => {
    setPrintTarget(target);
    window.requestAnimationFrame(() => window.print());
  };
  const post = async (url, method = 'POST', body) => {
    setNotice('');
    try {
      await adminApi(url, { method, ...(body ? { body } : {}) });
      setNotice('Đã lưu thay đổi.');
      setReload((value) => value + 1);
    } catch (failure) {
      setNotice(failure.message || 'Không thể lưu thay đổi.');
    }
  };
  const saveRules = async (event) => {
    event.preventDefault();
    try {
      const settingValue = JSON.parse(rulesJson);
      await post(adminEndpoints.payrollSettings(), 'PUT', {
        settingKey: 'PAYROLL_RULES',
        effectiveFrom: rulesFrom,
        settingValue,
        note: 'Cấu hình HR theo quy định áp dụng',
      });
    } catch (failure) {
      setNotice(failure instanceof SyntaxError ? 'JSON cấu hình không hợp lệ.' : failure.message);
    }
  };
  const generate = (event) => {
    event.preventDefault();
    try {
      const parsed = JSON.parse(dependentCountsJson);
      if (!parsed || Array.isArray(parsed) || typeof parsed !== 'object')
        throw new Error('Cần nhập object JSON với mã nhân viên làm khóa.');
      void post(adminEndpoints.generatePayroll(), 'POST', {
        year: Number(year),
        month: Number(month),
        standardPaidWorkdays: Number(standardDays),
        dependentCounts: parsed,
      });
    } catch (failure) {
      setNotice(failure.message || 'JSON số người phụ thuộc không hợp lệ.');
    }
  };
  const slips = hr ? data?.payslips || [] : data || [];
  const annualTotals = slips.reduce(
    (totals, slip) => ({
      gross: totals.gross + Number(slip.grossEarnings || 0) + Number(slip.separateBenefits || 0),
      deductions: totals.deductions + Number(slip.employeeDeductions || 0),
      takeHome: totals.takeHome + Number(slip.takeHomePay || 0),
    }),
    { gross: 0, deductions: 0, takeHome: 0 },
  );
  const latestPeriod = (periods.data || []).find(
    (period) => period.year === year && period.month === month,
  );
  const payrollLoading = loading || (hr && periods.loading);
  const payrollError = hr ? periods.error || (latestPeriod ? error : '') : error;
  const periodLabel = `${year}/${String(month).padStart(2, '0')}`;
  const dependentEntries = Object.entries(dependentCounts);

  return (
    <section className="admin-panel hr-workspace">
      <PanelTitle
        title={hr ? 'Bảng lương' : 'Phiếu lương của tôi'}
        subtitle={
          hr
            ? 'Cấu hình, lập, duyệt và công bố lương theo từng kỳ.'
            : 'Chỉ hiển thị phiếu lương đã được nhân sự công bố.'
        }
      />
      {hr ? (
        <>
          <form className="hr-settings-form hr-payroll-settings" onSubmit={saveRules}>
            <div className="hr-payroll-section-head">
              <div>
                <h3>Cấu hình tính lương hiệu lực theo ngày</h3>
                <p>
                  Nhập mức thuế, bảo hiểm, lịch làm và hệ số tăng ca đã được HR xác nhận. Hệ thống
                  không tự đặt mức pháp định.
                </p>
              </div>
              <label className="hr-effective-date">
                Hiệu lực từ
                <input
                  type="date"
                  required
                  value={rulesFrom}
                  onChange={(event) => setRulesFrom(event.target.value)}
                />
              </label>
            </div>
            {setting.error && (
              <div className="hr-span-full">
                <ListError
                  message={setting.error}
                  onRetry={() => setReload((value) => value + 1)}
                />
              </div>
            )}
            <div className="hr-rule-preset">
              <span>
                Mẫu 2026 chỉ điền vào biểu mẫu khi bạn chọn; hệ thống không tự lưu. Kiểm tra lịch
                làm, địa bàn và căn cứ bảo hiểm trước khi lưu.
              </span>
              <button type="button" onClick={() => setRulesJson(payrollRulesJson())}>
                Dùng cấu hình đề xuất 2026
              </button>
            </div>

            <div className="hr-rule-group">
              <h4>1. Lịch làm việc &amp; giờ chuẩn</h4>
              <div className="hr-rule-grid-2">
                <label>
                  Số giờ làm mỗi ngày
                  <input
                    type="number"
                    min="1"
                    max="24"
                    step="0.5"
                    value={rules.hoursPerWorkday ?? 8}
                    onChange={(event) =>
                      updateRules({ hoursPerWorkday: Number(event.target.value) || 0 })
                    }
                  />
                </label>
                <div className="hr-field-block">
                  <span className="hr-field-label">Ngày làm việc trong tuần</span>
                  <div className="hr-weekday-pills">
                    {WEEKDAY_OPTIONS.map(([dayNum, dayLabel]) => {
                      const active = (rules.workingWeekdays || []).includes(dayNum);
                      return (
                        <button
                          key={dayNum}
                          type="button"
                          className={`hr-weekday-pill${active ? ' is-active' : ''}`}
                          aria-pressed={active}
                          onClick={() => toggleWeekday(dayNum)}
                        >
                          {dayLabel}
                        </button>
                      );
                    })}
                  </div>
                </div>
              </div>
              <div className="hr-field-block">
                <span className="hr-field-label">Ngày nghỉ lễ trong năm</span>
                <div className="hr-holiday-picker">
                  <input
                    type="date"
                    value={holidayInput}
                    onChange={(event) => setHolidayInput(event.target.value)}
                    aria-label="Chọn ngày nghỉ lễ"
                  />
                  <button type="button" onClick={addHoliday}>
                    + Thêm ngày lễ
                  </button>
                </div>
                {(rules.publicHolidays || []).length > 0 && (
                  <div className="hr-chip-list">
                    {rules.publicHolidays.map((date) => (
                      <span key={date} className="hr-chip">
                        {date}
                        <button
                          type="button"
                          aria-label={`Xóa ngày lễ ${date}`}
                          onClick={() => removeHoliday(date)}
                        >
                          ×
                        </button>
                      </span>
                    ))}
                  </div>
                )}
              </div>
            </div>

            <div className="hr-rule-group">
              <h4>2. Bảo hiểm &amp; giảm trừ gia cảnh</h4>
              <div className="hr-rule-grid-2">
                <label>
                  Bảo hiểm nhân viên đóng (%)
                  <input
                    type="number"
                    min="0"
                    max="100"
                    step="0.1"
                    value={toPercent(rules.employeeInsuranceRate)}
                    onChange={(event) =>
                      updateRules({ employeeInsuranceRate: fromPercent(event.target.value) })
                    }
                  />
                </label>
                <label>
                  Bảo hiểm doanh nghiệp đóng (%)
                  <input
                    type="number"
                    min="0"
                    max="100"
                    step="0.1"
                    value={toPercent(rules.employerContributionRate)}
                    onChange={(event) =>
                      updateRules({ employerContributionRate: fromPercent(event.target.value) })
                    }
                  />
                </label>
                <label>
                  Giảm trừ bản thân (VNĐ / tháng)
                  <input
                    type="number"
                    min="0"
                    step="100000"
                    value={rules.personalTaxAllowance ?? 0}
                    onChange={(event) =>
                      updateRules({ personalTaxAllowance: Number(event.target.value) || 0 })
                    }
                  />
                </label>
                <label>
                  Giảm trừ mỗi người phụ thuộc (VNĐ / tháng)
                  <input
                    type="number"
                    min="0"
                    step="100000"
                    value={rules.dependentTaxAllowance ?? 0}
                    onChange={(event) =>
                      updateRules({ dependentTaxAllowance: Number(event.target.value) || 0 })
                    }
                  />
                </label>
              </div>
            </div>

            <div className="hr-rule-group">
              <h4>3. Hệ số tăng ca &amp; làm đêm</h4>
              <div className="hr-rule-grid-3">
                <label>
                  Tăng ca ngày thường (lần)
                  <input
                    type="number"
                    min="1"
                    step="0.1"
                    value={rules.normalOvertimeMultiplier ?? 1.5}
                    onChange={(event) =>
                      updateRules({ normalOvertimeMultiplier: Number(event.target.value) || 1 })
                    }
                  />
                </label>
                <label>
                  Tăng ca ngày nghỉ (lần)
                  <input
                    type="number"
                    min="1"
                    step="0.1"
                    value={rules.restDayOvertimeMultiplier ?? 2}
                    onChange={(event) =>
                      updateRules({ restDayOvertimeMultiplier: Number(event.target.value) || 1 })
                    }
                  />
                </label>
                <label>
                  Tăng ca ngày lễ (lần)
                  <input
                    type="number"
                    min="1"
                    step="0.1"
                    value={rules.holidayOvertimeMultiplier ?? 3}
                    onChange={(event) =>
                      updateRules({ holidayOvertimeMultiplier: Number(event.target.value) || 1 })
                    }
                  />
                </label>
                <label>
                  Phụ cấp làm đêm (+lần)
                  <input
                    type="number"
                    min="0"
                    step="0.05"
                    value={rules.nightWorkPremiumMultiplier ?? 0.3}
                    onChange={(event) =>
                      updateRules({ nightWorkPremiumMultiplier: Number(event.target.value) || 0 })
                    }
                  />
                </label>
                <label>
                  Phụ cấp tăng ca đêm (+lần)
                  <input
                    type="number"
                    min="0"
                    step="0.05"
                    value={rules.nightOvertimeAdditionalMultiplier ?? 0.2}
                    onChange={(event) =>
                      updateRules({
                        nightOvertimeAdditionalMultiplier: Number(event.target.value) || 0,
                      })
                    }
                  />
                </label>
              </div>
            </div>

            <div className="hr-rule-group">
              <div className="hr-rule-group-head">
                <h4>4. Biểu thuế thu nhập cá nhân (TNCN)</h4>
                <button type="button" onClick={addBracket}>
                  + Thêm bậc thuế
                </button>
              </div>
              <div className="hr-tax-table-wrap">
                <table className="hr-tax-table">
                  <thead>
                    <tr>
                      <th>Bậc</th>
                      <th>Thu nhập tính thuế từ (VNĐ)</th>
                      <th>Đến (VNĐ, trống = không giới hạn)</th>
                      <th>Thuế suất (%)</th>
                      <th />
                    </tr>
                  </thead>
                  <tbody>
                    {(rules.taxBrackets || []).map((bracket, index) => (
                      <tr key={index}>
                        <td>Bậc {index + 1}</td>
                        <td>
                          <input
                            type="number"
                            min="0"
                            step="500000"
                            aria-label={`Bậc ${index + 1} từ`}
                            value={bracket.lowerBound ?? 0}
                            onChange={(event) =>
                              updateBracket(index, 'lowerBound', event.target.value)
                            }
                          />
                        </td>
                        <td>
                          <input
                            type="number"
                            min="0"
                            step="500000"
                            placeholder="Không giới hạn"
                            aria-label={`Bậc ${index + 1} đến`}
                            value={bracket.upperBound ?? ''}
                            onChange={(event) =>
                              updateBracket(index, 'upperBound', event.target.value)
                            }
                          />
                        </td>
                        <td>
                          <input
                            type="number"
                            min="0"
                            max="100"
                            step="0.5"
                            aria-label={`Bậc ${index + 1} thuế suất`}
                            value={toPercent(bracket.rate)}
                            onChange={(event) => updateBracket(index, 'rate', event.target.value)}
                          />
                        </td>
                        <td>
                          <button
                            type="button"
                            className="hr-danger"
                            onClick={() => removeBracket(index)}
                          >
                            Xóa
                          </button>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>

            <details className="hr-advanced-json hr-span-full">
              <summary>Xem / chỉnh sửa nâng cao (JSON cho kỹ thuật)</summary>
              <label className="hr-json-field">
                Quy tắc PAYROLL_RULES (JSON)
                <textarea
                  className="hr-code-textarea"
                  required
                  rows="8"
                  value={rulesJson}
                  onChange={(event) => setRulesJson(event.target.value)}
                />
              </label>
            </details>

            <div className="hr-payroll-form-actions hr-span-full">
              <button className="admin-primary" type="submit">
                Lưu cấu hình
              </button>
            </div>
          </form>

          <form className="hr-payroll-period-card" onSubmit={generate}>
            <div className="hr-payroll-section-head">
              <div>
                <h3>Lập &amp; quản lý kỳ lương {periodLabel}</h3>
                <p>
                  Chọn tháng, ngày công chuẩn và khai báo người phụ thuộc (nếu có) để tạo hoặc cập
                  nhật kỳ lương nháp.
                </p>
              </div>
              {latestPeriod ? (
                <div className="hr-payroll-status-actions">
                  <span
                    className={`hr-period-badge is-${String(latestPeriod.status || '').toLowerCase()}`}
                  >
                    {PERIOD_STATUS_LABELS[latestPeriod.status] || latestPeriod.status}
                  </span>
                  {latestPeriod.status === 'DRAFT' && (
                    <button
                      type="button"
                      onClick={() => post(adminEndpoints.reviewPayroll(year, month))}
                    >
                      Duyệt kỳ lương
                    </button>
                  )}
                  {latestPeriod.status === 'REVIEWED' && (
                    <button
                      type="button"
                      onClick={() => post(adminEndpoints.publishPayroll(year, month))}
                    >
                      Công bố phiếu lương
                    </button>
                  )}
                </div>
              ) : (
                !periods.loading && (
                  <span className="hr-period-badge is-empty">Chưa có kỳ lương</span>
                )
              )}
            </div>
            {!latestPeriod && !periods.loading && (
              <p className="hr-notice">
                Chưa có kỳ lương cho tháng đang chọn. Hãy kiểm tra cấu hình và tạo kỳ lương nháp.
              </p>
            )}
            <div className="hr-payroll-fields">
              <label>
                Năm hiện hành
                <input type="text" className="hr-static-input" readOnly value={year} />
              </label>
              <label>
                Tháng
                <select value={month} onChange={(event) => setMonth(Number(event.target.value))}>
                  {monthNames.map((item) => (
                    <option key={item} value={item}>
                      Tháng {item}
                    </option>
                  ))}
                </select>
              </label>
              <label>
                Ngày công chuẩn
                <input
                  type="number"
                  min="0.5"
                  max="31"
                  step="0.5"
                  required
                  value={standardDays}
                  onChange={(event) => setStandardDays(event.target.value)}
                />
              </label>
            </div>

            <div className="hr-dependents-box">
              <span className="hr-field-label">Người phụ thuộc (giảm trừ gia cảnh)</span>
              <small>
                Mặc định nhân viên có 0 người phụ thuộc. Chỉ cần thêm những nhân viên có người phụ
                thuộc trong kỳ này.
              </small>
              <div className="hr-dependents-picker">
                {employees.length > 0 ? (
                  <select
                    aria-label="Chọn nhân viên có người phụ thuộc"
                    value={selectedDependentEmployee}
                    onChange={(event) => setSelectedDependentEmployee(event.target.value)}
                  >
                    <option value="">-- Chọn nhân viên --</option>
                    {employees.map((employee) => (
                      <option key={employee.id} value={String(employee.id)}>
                        {employee.employeeCode} · {employee.fullName}
                      </option>
                    ))}
                  </select>
                ) : (
                  <input
                    type="text"
                    placeholder="Nhập mã ID nhân viên (vd: 42)"
                    aria-label="Mã ID nhân viên có người phụ thuộc"
                    value={selectedDependentEmployee}
                    onChange={(event) => setSelectedDependentEmployee(event.target.value)}
                  />
                )}
                <input
                  type="number"
                  min="1"
                  max="20"
                  step="1"
                  aria-label="Số người phụ thuộc"
                  value={selectedDependentCount}
                  onChange={(event) => setSelectedDependentCount(event.target.value)}
                />
                <button type="button" onClick={upsertDependent}>
                  + Thêm
                </button>
              </div>
              {dependentEntries.length > 0 && (
                <div className="hr-dependents-list">
                  {dependentEntries.map(([employeeKey, count]) => {
                    const matched = employees.find(
                      (employee) => String(employee.id) === String(employeeKey),
                    );
                    const label = matched
                      ? `${matched.employeeCode} · ${matched.fullName}`
                      : `Nhân viên #${employeeKey}`;
                    return (
                      <div key={employeeKey} className="hr-dependent-row">
                        <span>{label}</span>
                        <div className="hr-dependent-controls">
                          <input
                            type="number"
                            min="0"
                            max="20"
                            value={count}
                            aria-label={`Số người phụ thuộc của ${label}`}
                            onChange={(event) =>
                              updateDependentCount(employeeKey, event.target.value)
                            }
                          />
                          <span>người</span>
                          <button
                            type="button"
                            className="hr-danger"
                            onClick={() => updateDependentCount(employeeKey, 0)}
                          >
                            Xóa
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            <div className="hr-payroll-form-actions">
              <button className="admin-primary" type="submit">
                Tạo kỳ lương nháp
              </button>
            </div>
          </form>
        </>
      ) : (
        <div className="hr-filter-row">
          <label>
            Năm hiện hành
            <input type="text" className="hr-static-input" readOnly value={year} />
          </label>
        </div>
      )}
      {payrollLoading ? (
        <PanelLoading />
      ) : payrollError ? (
        <ListError message={payrollError} onRetry={() => setReload((value) => value + 1)} />
      ) : slips.length === 0 ? (
        <div className="hr-payroll-empty-card">
          <p className="admin-table-empty">
            {hr ? 'Chưa có bảng lương cho kỳ này.' : 'Chưa có phiếu lương công bố trong năm này.'}
          </p>
        </div>
      ) : hr ? (
        <div className="hr-payroll-table-card">
          <Table
            headers={[
              'Nhân viên',
              'Ngày công',
              'Tổng thu nhập',
              'Khấu trừ',
              'Thực nhận',
              'Trạng thái',
            ]}
          >
            {slips.map((slip) => (
              <tr key={slip.id}>
                <td>
                  {slip.employeeCode} · {slip.employeeName}
                </td>
                <td>{slip.paidEquivalentDays}</td>
                <td>{money(slip.grossEarnings + slip.separateBenefits)}</td>
                <td>
                  {money(slip.employeeDeductions)}
                  {slip.uncollectedDeductions > 0 && (
                    <small>Chưa thu: {money(slip.uncollectedDeductions)}</small>
                  )}
                </td>
                <td>
                  <b>{money(slip.takeHomePay)}</b>
                </td>
                <td>{slip.status}</td>
              </tr>
            ))}
          </Table>
        </div>
      ) : (
        <>
          <button className="hr-annual-print" onClick={() => printPayslip('annual')}>
            In bảng lương năm {year}
          </button>
          <div className="hr-pay-totals hr-annual-summary">
            <span>
              Tổng thu nhập năm <b>{money(annualTotals.gross)}</b>
            </span>
            <span>
              Tổng khấu trừ năm <b>{money(annualTotals.deductions)}</b>
            </span>
            <span>
              Tổng thực nhận năm <b>{money(annualTotals.takeHome)}</b>
            </span>
          </div>
          <div
            className={`hr-payslip-list${printTarget === 'annual' ? ' hr-print-annual' : printTarget !== null ? ' hr-print-monthly' : ''}`}
          >
            {slips.map((slip) => (
              <article
                className={`hr-payslip${printTarget === slip.id ? ' is-print-target' : ''}`}
                key={slip.id}
              >
                <div className="hr-payslip-head">
                  <div>
                    <h3>
                      {slip.year}/{String(slip.month).padStart(2, '0')} · Phiếu lương #
                      {slip.revision}
                    </h3>
                    <p>
                      {slip.employeeCode} · {slip.status}
                    </p>
                  </div>
                  <button onClick={() => printPayslip(slip.id)}>In phiếu tháng</button>
                </div>
                <div className="hr-pay-totals">
                  <span>
                    Tổng thu nhập <b>{money(slip.grossEarnings + slip.separateBenefits)}</b>
                  </span>
                  <span>
                    Khấu trừ <b>{money(slip.employeeDeductions)}</b>
                  </span>
                  <span>
                    Thực nhận <b>{money(slip.takeHomePay)}</b>
                  </span>
                </div>
                <Table headers={['Khoản mục', 'Loại', 'Số tiền']}>
                  {(slip.lines || []).map((line, index) => (
                    <tr key={line.id || `${line.code}-${index}`}>
                      <td>{line.description}</td>
                      <td>{line.lineType}</td>
                      <td>{money(line.amount)}</td>
                    </tr>
                  ))}
                </Table>
                {slip.uncollectedDeductions > 0 && (
                  <p role="note">
                    Khoản khấu trừ chưa thu trong kỳ: {money(slip.uncollectedDeductions)}. Hãy liên
                    hệ nhân sự để được hướng dẫn.
                  </p>
                )}
              </article>
            ))}
          </div>
        </>
      )}
      {notice && (
        <p role="status" className="hr-notice">
          {notice}
        </p>
      )}
    </section>
  );
}
