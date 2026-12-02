import React from 'react';
import { usePromotionCampaigns } from './promotion-campaigns/usePromotionCampaigns';
import { PromotionCampaignList } from './promotion-campaigns/PromotionCampaignList';
import { PromotionCampaignEditor } from './promotion-campaigns/PromotionCampaignEditor';
import { PromotionCampaignDetails } from './promotion-campaigns/PromotionCampaignDetails';

export default function PromotionCampaigns() {
  const campaignState = usePromotionCampaigns();
  const {
    campaigns, setPage, totalPages, searchText, setSearchText, search,
    listLoading, listError, notice, products, vouchers, invoicePresets, productPresets,
    optionsLoading, optionsError, editor, setEditor, editingId, setEditingId,
    formError, saving, detailId, detail, detailLoading, detailError, deletingId,
    closeDetail, productNames, voucherCodes, searchCampaigns, openCreate,
    openEdit, openDetail, updateRule, addRule, removeRule, saveCampaign,
    deleteCampaign, currentPage,
  } = campaignState;

  return (
    <section className="admin-panel promotion-campaigns">
      <div className={`promotion-split-layout${detailId !== null ? ' has-detail' : ''}`}>
        <div className="promotion-split-main">
          <PromotionCampaignList
            campaigns={campaigns}
            setPage={setPage}
            totalPages={totalPages}
            searchText={searchText}
            setSearchText={setSearchText}
            search={search}
            listLoading={listLoading}
            listError={listError}
            notice={notice}
            searchCampaigns={searchCampaigns}
            openCreate={openCreate}
            openDetail={openDetail}
            openEdit={openEdit}
            saving={saving}
            deletingId={deletingId}
            deleteCampaign={deleteCampaign}
            currentPage={currentPage}
            selectedDetailId={detailId}
          />
        </div>
        {detailId !== null && (
          <PromotionCampaignDetails
            detailId={detailId}
            closeDetail={closeDetail}
            detailLoading={detailLoading}
            detailError={detailError}
            detail={detail}
            productNames={productNames}
            voucherCodes={voucherCodes}
          />
        )}
      </div>
      <PromotionCampaignEditor
        editor={editor}
        setEditor={setEditor}
        editingId={editingId}
        setEditingId={setEditingId}
        saving={saving}
        optionsError={optionsError}
        saveCampaign={saveCampaign}
        optionsLoading={optionsLoading}
        products={products}
        vouchers={vouchers}
        invoicePresets={invoicePresets}
        productPresets={productPresets}
        addRule={addRule}
        productNames={productNames}
        voucherCodes={voucherCodes}
        updateRule={updateRule}
        removeRule={removeRule}
        formError={formError}
      />
    </section>
  );
}
