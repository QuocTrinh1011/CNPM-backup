import React, { useEffect, useState } from 'react';
import { adminApi, adminEndpoints } from '../../api/manager-api';
import { ListError, PageControls, PanelLoading, PanelTitle, Table } from './ManagerComponents';
import { InlineNotice, ManagerDialog } from './ManagerKit';

const localDate = () => {
  const date = new Date();
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
};
const emptyForm = () => ({
  fullName: '',
  email: '',
  phone: '',
  temporaryPassword: '',
  employeeCode: '',
  educationLevel: '',
  jobTitle: '',
  permissionProfile: 'STAFF',
  workArea: 'GENERAL',
  employmentStatus: 'ACTIVE',
  hireDate: localDate(),
  resignationDate: '',
  monthlyBaseSalary: '0',
  insuranceSalaryBase: '0',
  reportsToEmployeeId: '',
  emergencyContactName: '',
  emergencyContactPhone: '',
  emergencyContactRelationship: '',
});
const editableFields = [
  ['fullName', 'Họ và tên', 'text'],
  ['email', 'Email', 'email'],
  ['phone', 'Điện thoại', 'tel'],
  ['employeeCode', 'Mã nhân viên', 'text'],
  ['educationLevel', 'Trình độ', 'text'],
  ['jobTitle', 'Chức danh', 'text'],
  ['hireDate', 'Ngày nhận việc', 'date'],
  ['resignationDate', 'Ngày nghỉ việc', 'date'],
  ['monthlyBaseSalary', 'Lương tháng', 'number'],
  ['insuranceSalaryBase', 'Mức lương đóng bảo hiểm', 'number'],
  ['emergencyContactName', 'Người liên hệ khẩn cấp', 'text'],
  ['emergencyContactPhone', 'Số điện thoại khẩn cấp', 'tel'],
  ['emergencyContactRelationship', 'Mối quan hệ', 'text'],
];

export default function ManagerEmployees() {
  const [query, setQuery] = useState('');
  const [searchQuery, setSearchQuery] = useState('');
  const [status, setStatus] = useState('ACTIVE');
  const [page, setPage] = useState(0);
  const [data, setData] = useState(null);
  const [teamLeads, setTeamLeads] = useState([]);
  const [error, setError] = useState('');
  const [reload, setReload] = useState(0);
  const [formMode, setFormMode] = useState(null);
  const [form, setForm] = useState(emptyForm);
  const [selectedId, setSelectedId] = useState(null);
  const [selectedEmployee, setSelectedEmployee] = useState(null);
  const [confirmEmployee, setConfirmEmployee] = useState(null);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState(null);

  useEffect(() => {
    if (query === searchQuery) return;
    const timeout = setTimeout(() => {
      setPage(0);
      setSearchQuery(query);
    }, 300);
    return () => clearTimeout(timeout);
  }, [query, searchQuery]);

  useEffect(() => {
    const controller = new AbortController();
    setData(null);
    setError('');
    adminApi(adminEndpoints.employees({ q: searchQuery, status, page, size: 15 }), {
      signal: controller.signal,
    })
      .then((result) => {
        if (!controller.signal.aborted) setData(result);
      })
      .catch((reason) => {
        if (!controller.signal.aborted)
          setError(reason.message || 'Không tải được danh sách nhân viên.');
      });
    return () => controller.abort();
  }, [searchQuery, status, page, reload]);

  useEffect(() => {
    const controller = new AbortController();
    adminApi(
      adminEndpoints.employees({
        status: 'ACTIVE',
        permissionProfile: 'TEAM_LEAD',
        page: 0,
        size: 100,
      }),
      { signal: controller.signal },
    )
      .then((result) => {
        if (!controller.signal.aborted) setTeamLeads(result.content || []);
      })
      .catch(() => {
        if (!controller.signal.aborted) setTeamLeads([]);
      });
    return () => controller.abort();
  }, [reload]);

  const beginCreate = () => {
    setSelectedId(null);
    setSelectedEmployee(null);
    setForm(emptyForm());
    setFormMode('create');
    setNotice(null);
  };
  const beginEdit = (employee) => {
    setSelectedId(employee.id);
    setSelectedEmployee(employee);
    setForm({
      ...emptyForm(),
      ...employee,
      temporaryPassword: '',
      reportsToEmployeeId: employee.reportsToEmployeeId || '',
      hireDate: employee.hireDate || '',
      resignationDate: employee.resignationDate || '',
    });
    setFormMode('edit');
    setNotice(null);
  };
  const closeForm = () => {
    if (!busy) setFormMode(null);
  };
  const setField = (field, value) => setForm((current) => ({ ...current, [field]: value }));
  const save = async (event) => {
    event.preventDefault();
    setBusy(true);
    setNotice(null);
    const { temporaryPassword, resignationDate, employmentStatus, ...profileFields } = form;
    const body = {
      ...profileFields,
      monthlyBaseSalary: Number(form.monthlyBaseSalary),
      insuranceSalaryBase: Number(form.insuranceSalaryBase),
      reportsToEmployeeId: form.reportsToEmployeeId ? Number(form.reportsToEmployeeId) : null,
      ...(formMode === 'create'
        ? { temporaryPassword }
        : { resignationDate: resignationDate || null, employmentStatus }),
    };
    if (
      formMode === 'edit' &&
      selectedEmployee?.reportsToEmployeeId &&
      Number(form.reportsToEmployeeId) === selectedEmployee.reportsToEmployeeId &&
      !teamLeads.some((lead) => lead.id === selectedEmployee.reportsToEmployeeId)
    ) {
      delete body.reportsToEmployeeId;
    }
    for (const key of ['monthlyBaseSalary', 'insuranceSalaryBase'])
      if (!Number.isFinite(body[key])) delete body[key];
    try {
      await adminApi(
        formMode === 'create'
          ? adminEndpoints.createEmployee()
          : adminEndpoints.updateEmployee(selectedId),
        {
          method: formMode === 'create' ? 'POST' : 'PUT',
          body,
        },
      );
      setNotice({
        tone: 'success',
        text:
          formMode === 'create'
            ? 'Đã tạo hồ sơ và tài khoản nhân viên.'
            : 'Đã cập nhật hồ sơ nhân viên.',
      });
      setFormMode(null);
      setReload((value) => value + 1);
    } catch (failure) {
      setNotice({ tone: 'danger', text: failure.message || 'Không thể lưu hồ sơ nhân viên.' });
    } finally {
      setBusy(false);
    }
  };
  const deactivate = async () => {
    if (!confirmEmployee) return;
    setBusy(true);
    try {
      await adminApi(adminEndpoints.deactivateEmployee(confirmEmployee.id), { method: 'DELETE' });
      setNotice({ tone: 'success', text: `Đã ngừng hoạt động ${confirmEmployee.fullName}.` });
      setConfirmEmployee(null);
      setReload((value) => value + 1);
    } catch (failure) {
      setNotice({
        tone: 'danger',
        text: failure.message || 'Không thể ngừng hoạt động nhân viên.',
      });
    } finally {
      setBusy(false);
    }
  };

  return (
    <section className="admin-panel hr-workspace">
      <PanelTitle
        title="Danh sách nhân viên"
        subtitle="HR quản lý hồ sơ và tình trạng làm việc. Admin quản lý quyền truy cập hệ thống."
      />
      <div className="hr-directory-toolbar">
        <label className="admin-search-wrap">
          Tìm nhân viên
          <input
            type="search"
            aria-label="Tìm nhân viên"
            value={query}
            placeholder="Tên hoặc email"
            onChange={(event) => setQuery(event.target.value)}
          />
        </label>
        <label className="hr-status-filter">
          Tình trạng nhân viên
          <select
            aria-label="Tình trạng nhân viên"
            value={status}
            onChange={(event) => {
              setPage(0);
              setStatus(event.target.value);
            }}
          >
            <option value="ACTIVE">Đang làm việc</option>
            <option value="INACTIVE">Đã nghỉ / đã khóa</option>
            <option value="ALL">Tất cả hồ sơ</option>
          </select>
        </label>
        <button className="admin-primary" type="button" onClick={beginCreate}>
          Thêm nhân viên
        </button>
      </div>
      <div className="hr-role-guidance" aria-label="Giải thích quyền nhân sự">
        <p>
          <b>Nhân viên (STAFF):</b> tự phục vụ hồ sơ, đơn nghỉ và bảng lương của chính mình.
        </p>
        <p>
          <b>Trưởng nhóm (TEAM_LEAD):</b> xem hồ sơ nhóm trực tiếp và chấm công cho nhóm.
        </p>
        <p>
          <b>Khu vực Kho:</b> cấp quyền tác vụ kho, không cấp quyền duyệt phiếu.
        </p>
      </div>
      {error ? (
        <ListError message={error} onRetry={() => setReload((value) => value + 1)} />
      ) : !data ? (
        <PanelLoading />
      ) : (
        <>
          {data.content?.length ? (
            <Table
              headers={[
                'ID',
                'Mã NV',
                'Nhân viên',
                'Chức danh',
                'Điện thoại',
                'Tình trạng',
                'Thao tác',
              ]}
            >
              {data.content.map((employee) => (
                <tr key={employee.id}>
                  <td>{employee.id}</td>
                  <td>{employee.employeeCode || '—'}</td>
                  <td>
                    <div className="hr-employee-cell">
                      <b>{employee.fullName}</b>
                      <small>{employee.email || '—'}</small>
                    </div>
                  </td>
                  <td>
                    <div className="hr-employee-cell">
                      <span>{employee.jobTitle || '—'}</span>
                      <small>
                        {employee.permissionProfile === 'TEAM_LEAD' ? 'Trưởng nhóm' : 'Nhân viên'}
                      </small>
                    </div>
                  </td>
                  <td>{employee.phone || '—'}</td>
                  <td>
                    {employee.archived
                      ? 'Đã lưu trữ'
                      : employee.employmentStatus === 'ACTIVE' && !employee.locked
                        ? 'Đang làm việc'
                        : employee.employmentStatus === 'RESIGNED'
                          ? 'Nghỉ việc'
                          : employee.employmentStatus === 'TERMINATED'
                            ? 'Đã chấm dứt'
                            : 'Đã khóa'}
                  </td>
                  <td className="hr-inline-actions">
                    {employee.archived ? (
                      <span>Chỉ xem</span>
                    ) : (
                      <>
                        <button
                          type="button"
                          onClick={() => beginEdit(employee)}
                          aria-label={`Sửa ${employee.fullName}`}
                        >
                          Sửa
                        </button>
                        <button
                          type="button"
                          className="hr-danger"
                          onClick={() => {
                            setNotice(null);
                            setConfirmEmployee(employee);
                          }}
                          aria-label={`Ngừng hoạt động ${employee.fullName}`}
                        >
                          Ngừng hoạt động
                        </button>
                      </>
                    )}
                  </td>
                </tr>
              ))}
            </Table>
          ) : (
            <p className="admin-table-empty">Chưa có nhân viên phù hợp.</p>
          )}
          <PageControls
            page={page}
            totalPages={data.totalPages || 0}
            totalElements={data.totalElements}
            onPage={setPage}
          />
        </>
      )}
      {notice && (!formMode || notice.tone === 'success') && (
        <InlineNotice tone={notice.tone}>{notice.text}</InlineNotice>
      )}
      <ManagerDialog
        open={!!formMode}
        onClose={closeForm}
        title={formMode === 'create' ? 'Thêm hồ sơ nhân viên' : 'Cập nhật hồ sơ nhân viên'}
        description="HR quản lý hồ sơ, hồ sơ liên hệ và tình trạng làm việc của nhân viên."
        size="lg"
      >
        <form className="hr-form-grid hr-employee-form" onSubmit={save}>
          {editableFields
            .filter(([field]) => (formMode === 'create' ? field !== 'resignationDate' : true))
            .map(([field, label, type]) => (
              <label key={field}>
                {label}
                <input
                  required={['fullName', 'email', 'employeeCode', 'jobTitle', 'hireDate'].includes(
                    field,
                  )}
                  type={type}
                  min={type === 'number' ? '0' : undefined}
                  step={type === 'number' ? '1000' : undefined}
                  value={form[field] ?? ''}
                  onChange={(event) => setField(field, event.target.value)}
                />
              </label>
            ))}
          {formMode === 'create' && (
            <label>
              Mật khẩu tạm thời
              <input
                aria-label="Mật khẩu tạm thời"
                type="password"
                required
                minLength="8"
                autoComplete="new-password"
                value={form.temporaryPassword}
                onChange={(event) => setField('temporaryPassword', event.target.value)}
              />
            </label>
          )}
          <label>
            Quyền trong nhóm
            <select
              value={form.permissionProfile || 'STAFF'}
              onChange={(event) => setField('permissionProfile', event.target.value)}
            >
              <option value="STAFF">Nhân viên</option>
              <option value="TEAM_LEAD">Trưởng nhóm</option>
            </select>
          </label>
          <label>
            Khu vực làm việc
            <select
              aria-label="Khu vực làm việc"
              value={form.workArea || 'GENERAL'}
              onChange={(event) => setField('workArea', event.target.value)}
            >
              <option value="GENERAL">Chung</option>
              <option value="SALES">Bán hàng</option>
              <option value="WAREHOUSE">Kho</option>
            </select>
          </label>
          <label>
            Trưởng nhóm trực tiếp
            <select
              value={form.reportsToEmployeeId || ''}
              onChange={(event) => setField('reportsToEmployeeId', event.target.value)}
            >
              {(formMode === 'create' || !selectedEmployee?.reportsToEmployeeId) && (
                <option value="">Không gán trưởng nhóm</option>
              )}
              {formMode === 'edit' &&
                selectedEmployee?.reportsToEmployeeId &&
                !teamLeads.some((lead) => lead.id === selectedEmployee.reportsToEmployeeId) && (
                  <option value={selectedEmployee.reportsToEmployeeId}>
                    ID {selectedEmployee.reportsToEmployeeId} · trưởng nhóm hiện tại (giữ nguyên)
                  </option>
                )}
              {teamLeads
                .filter((lead) => lead.id !== selectedId)
                .map((lead) => (
                  <option key={lead.id} value={lead.id}>
                    {lead.fullName} · {lead.employeeCode || `ID ${lead.id}`}
                  </option>
                ))}
            </select>
          </label>
          <p className="hr-form-help">
            Chỉ nhân sự đang làm việc có quyền Trưởng nhóm mới xuất hiện trong danh sách.
          </p>
          {formMode === 'edit' && (
            <label>
              Tình trạng
              <select
                value={form.employmentStatus || 'ACTIVE'}
                onChange={(event) => setField('employmentStatus', event.target.value)}
              >
                <option value="ACTIVE">Đang làm việc</option>
                <option value="RESIGNED">Nghỉ việc</option>
                <option value="TERMINATED">Đã chấm dứt</option>
              </select>
            </label>
          )}
          {notice?.tone === 'danger' && <InlineNotice tone="danger">{notice.text}</InlineNotice>}
          <div className="admin-dialog-actions">
            <button
              type="button"
              className="admin-dialog-cancel"
              disabled={busy}
              onClick={closeForm}
            >
              Hủy
            </button>
            <button className="admin-primary" type="submit" disabled={busy}>
              {busy ? 'Đang lưu…' : formMode === 'create' ? 'Tạo hồ sơ' : 'Lưu hồ sơ'}
            </button>
          </div>
        </form>
      </ManagerDialog>
      <ManagerDialog
        open={!!confirmEmployee}
        onClose={() => {
          if (!busy) setConfirmEmployee(null);
        }}
        title="Ngừng hoạt động nhân viên?"
        actions={
          <>
            <button
              type="button"
              className="admin-dialog-cancel"
              disabled={busy}
              onClick={() => setConfirmEmployee(null)}
            >
              Hủy
            </button>
            <button
              type="button"
              className="admin-primary admin-danger-button"
              disabled={busy}
              onClick={deactivate}
            >
              {busy ? 'Đang xử lý…' : 'Xác nhận ngừng hoạt động'}
            </button>
          </>
        }
      >
        <p>
          {confirmEmployee?.fullName} sẽ không thể tiếp tục đăng nhập. Hồ sơ chấm công và phiếu
          lương cũ vẫn được giữ lại.
        </p>
      </ManagerDialog>
    </section>
  );
}
