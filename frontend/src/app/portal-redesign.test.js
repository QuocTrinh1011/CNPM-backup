// @vitest-environment jsdom
// CSS contracts: new portal styles must not leak into the system Admin.
import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';

function normalizeCss(css) {
  return css
    .replaceAll('"', "'")
    .replace(/\s+/g, ' ')
    .replace(/\s*,\s*/g, ',');
}

function expectStyle(css, fragment) {
  expect(normalizeCss(css)).toContain(normalizeCss(fragment));
}

function readStyles(file) {
  return readFileSync(file, 'utf8').replace(
    /@import\s+["']([^"']+)["'];\r?\n?/g,
    (_rule, imported) => readStyles(path.resolve(path.dirname(file), imported)),
  );
}

const userStyles = readStyles('src/features/storefront/styles/storefront-theme.css');
const managerStyles = readFileSync('src/features/manager/styles/manager-redesign.css', 'utf8');
const cockpitStyles = readStyles('src/features/manager/styles/manager-ui.css');
const adminStyles = [
  'features/admin/styles/admin-governance.css',
  'features/admin/styles/admin-aurora.css',
].map((file) => readFileSync(`src/${file}`, 'utf8'));

function rules(css) {
  const style = document.createElement('style');
  style.textContent = css.replace(/^@import.*$/gm, '');
  document.head.append(style);
  const result = [];
  const walk = (entries) => {
    for (const rule of entries) {
      if (rule.selectorText) result.push(rule.selectorText);
      if (rule.cssRules) walk(rule.cssRules);
    }
  };
  walk(style.sheet.cssRules);
  style.remove();
  return result;
}

describe('portal redesign isolation', () => {
  it('scopes Aurora to the system Admin without restyling Manager or User', () => {
    for (const css of adminStyles) {
      for (const selector of rules(css))
        expect(selector).toMatch(/^\.admin-shell\.internal-portal/);
      expect(css).not.toContain('@import');
    }
    expectStyle(adminStyles[1], 'font-family: "Be Vietnam Pro"');
    expectStyle(adminStyles[1], 'pointer-events: none;');
  });
  it('keeps logout and portal links visible in mobile Admin', () => {
    expectStyle(adminStyles[1], '.internal-sidebar-footer { display: block;');
    expectStyle(adminStyles[1], '.internal-nav-link.external { display: inline-flex; }');
    expectStyle(adminStyles[1], '.internal-logout-btn { background: transparent;');
    expectStyle(adminStyles[1], '.internal-login button { color: #fff; }');
    expectStyle(adminStyles[1], '.internal-directory-panel { min-width: 0; width: 100%;');
  });
  it('keeps the Manager cockpit isolated from User and system Admin', () => {
    for (const selector of rules(cockpitStyles))
      expect(selector).toMatch(/^\.manager-(shell|login)/);
    expect(cockpitStyles).not.toContain('@import');
    expectStyle(cockpitStyles, 'font-family: "Be Vietnam Pro"');
    expectStyle(
      cockpitStyles,
      '.admin-primary { background: var(--admin-primary); color: var(--admin-on-primary); }',
    );
    expectStyle(cockpitStyles, 'max-height: 90dvh;');
    expect(cockpitStyles).not.toContain('.manager-login.admin-login-card');
  });
  it('retains tablet drawer behavior and mobile product cards in the cockpit', () => {
    expectStyle(cockpitStyles, '@media (max-width: 900px)');
    expectStyle(cockpitStyles, '.admin-mobile-toggle { display: grid;');
    expectStyle(cockpitStyles, '.admin-sidebar.is-open { transform: translateX(0); }');
    expectStyle(cockpitStyles, '.manager-product-table table { min-width: 0; }');
    expectStyle(cockpitStyles, 'prefers-reduced-motion');
  });
  it('ships only the editorial theme and keeps retired storefront layers out of the bundle', () => {
    const retired = [
      'src/features/storefront/styles/storefront-base.css',
      'src/features/storefront/styles/storefront-catalog.css',
      'src/features/storefront/styles/storefront-customer.css',
      'src/features/customer/customer-pages.css',
      'src/styles/styles/customer-surfaces.css',
    ];
    for (const file of retired) expect(existsSync(file)).toBe(false);
    const portal = readFileSync('src/app/portals/UserPortal.jsx', 'utf8');
    expect(portal).not.toMatch(/storefront-(base|catalog|customer)/);
  });
  it('keeps every User selector inside the storefront in all breakpoints', () => {
    const selectors = rules(userStyles);
    expect(selectors.length).toBeGreaterThan(50);
    for (const selector of selectors) expect(selector).toMatch(/^\.site-shell/);
    expectStyle(userStyles, "--sans: 'Be Vietnam Pro'");
    expect(normalizeCss(userStyles)).not.toContain(normalizeCss('[data-shop-theme="dark"]'));
  });
  it('keeps Manager selectors separate from Admin, including login and dark mode', () => {
    const selectors = rules(managerStyles);
    expect(selectors.length).toBeGreaterThan(30);
    for (const selector of selectors) expect(selector).toMatch(/^\.manager-(shell|login)/);
    expect(managerStyles).not.toMatch(/(^|\n):root\s*\{/);
    expectStyle(managerStyles, '[data-theme="dark"]');
  });
  it('keeps both purchase actions aligned and checkout single-column on small screens', () => {
    expect(normalizeCss(userStyles)).toMatch(
      /product-modal-actions \{[^}]*grid-template-columns: repeat\(2,minmax\(0,1fr\)\)/,
    );
    expect(normalizeCss(userStyles)).toMatch(
      /shop-checkout-grid \{ grid-template-columns: minmax\(0,1fr\)/,
    );
    expectStyle(userStyles, 'prefers-reduced-motion');
  });
  it('loads fonts once at the entry and keeps Manager login links in the same font', () => {
    const entry = readFileSync('index.html', 'utf8');
    expect(entry).toContain('family=Be+Vietnam+Pro');
    expect(entry.match(/fonts.googleapis.com\/css2/g)).toHaveLength(1);
    for (const file of [
      'styles/styles.css',
      'shared/styles/admin-design.css',
      'features/storefront/styles/storefront-theme.css',
      'features/manager/styles/manager-redesign.css',
    ]) {
      expect(readFileSync(`src/${file}`, 'utf8')).not.toContain('@import url');
    }
    expectStyle(managerStyles, '--mono: var(--sans)');
    expectStyle(managerStyles, 'input,a,small,label');
  });
  it('keeps mobile input text readable and stacks the Admin hero', () => {
    expectStyle(userStyles, 'textarea) { font-size: 18px; }');
    expectStyle(managerStyles, '.manager-login input { font-size: 18px; }');
    expectStyle(
      readFileSync('src/shared/styles/internal-portal.css', 'utf8'),
      '.internal-hero-banner { flex-direction: column;',
    );
  });
  it('keeps notices content-sized instead of stretching between top and bottom', () => {
    expect(normalizeCss(userStyles)).toMatch(/\.toast \{[^}]*top: auto;[^}]*height: auto;/);
    expectStyle(userStyles, 'bottom: calc(88px + env(safe-area-inset-bottom,0px))');
    const app = readFileSync('src/app/App.jsx', 'utf8');
    expect(app).toContain('aria-label="Đóng thông báo"');
    expect(app).toContain('window.clearTimeout(timer)');
  });
  it('aligns the Manager drawer and toggle at the tablet breakpoint', () => {
    const tablet = managerStyles.slice(
      managerStyles.indexOf('@media (max-width: 900px)'),
      managerStyles.indexOf('@media (max-width: 600px)'),
    );
    expectStyle(tablet, '.admin-mobile-toggle { display: grid;');
    expectStyle(tablet, 'transform: translateX(-105%)');
    expectStyle(tablet, '.admin-sidebar.is-open { transform: translateX(0); }');
    expectStyle(tablet, 'height: auto;');
  });
  it('emphasizes selected cart lines and keeps long tables within Manager', () => {
    expectStyle(userStyles, '.cart-line:has(.cart-line-checkbox:checked)');
    expectStyle(userStyles, 'font-variant-numeric: tabular-nums');
    expectStyle(managerStyles, 'max-width: 100%; overflow-x: auto;');
  });
});
