$(document).on('click', '[data-behaviour="bulk-action-checkbox"]', function(e) {
  if ($('[data-behaviour="bulk-action-checkbox"]').is(':checked')) {
    $('[data-section="bulk-action"]').removeClass('hidden')
    setBulkActionParams()
  } else {
    $('[data-section="bulk-action"]').addClass('hidden')
  }
});

$(document).on('click', '[data-behaviour="bulk-action-checkbox"]', function(e) {
  toggleBulkActionSection();
});

export function checkSelectedIds() {
  const urlParams = new URLSearchParams(window.location.search);
  const selectedIds = urlParams.get('selected_ids') ? urlParams.get('selected_ids').split(',') : [];
  const existingIds = selectedIds.filter(id => $(`[data-behaviour="bulk-action-checkbox"][data-ar-object-id="${id}"]`).length > 0);

  $('[data-behaviour="bulk-action-checkbox"]').prop('checked', false);

  $('[data-behaviour="bulk-action-select-all"]').prop('checked', false);

  if(existingIds.length === $('[data-behaviour="bulk-action-checkbox"]').length) { 
    $('[data-behaviour="bulk-action-select-all"]').prop('checked', true);
  }

  if (existingIds.length > 0) {
    existingIds.forEach(id => {
      $(`[data-behaviour="bulk-action-checkbox"][data-ar-object-id="${id}"]`).prop('checked', true);
    });
    setSelectedIds();
  } else {
    urlParams.delete('selected_ids');
    window.history.pushState({}, '', `${window.location.pathname}?${urlParams}`);
  }
}

$(document).ready(function() {
  checkSelectedIds();
});

$(document).on('change', '[data-behaviour="bulk-action-checkbox"], [data-behaviour="bulk-action-select-all"]', function(e) {
  setSelectedIds();
});

function setSelectedIds() {
  const selectedIds = $('[data-behaviour="bulk-action-checkbox"]:checked').map(function() {
    return $(this).data('ar-object-id');
  }).get();

  const url = new URL(window.location.href);
  const existingIds = selectedIds.filter(id => $(`[data-behaviour="bulk-action-checkbox"][data-ar-object-id="${id}"]`).length > 0);



  if (existingIds.length > 0) {
    url.searchParams.set('selected_ids', existingIds.join(','));
    window.history.pushState({}, '', url.toString());
    $('[data-section="bulk-action"]').removeClass('hidden');
    setBulkActionParams();
  } else {
    url.searchParams.delete('selected_ids');
    window.history.pushState({}, '', url.toString());
    $('[data-section="bulk-action"]').addClass('hidden');
  }
}

$(document).on('click', '[data-behaviour="bulk-action-select-all"]', function(e) {
  const isChecked = $(this).is(':checked');
  $('[data-behaviour="bulk-action-checkbox"]').prop('checked', isChecked);
  toggleBulkActionSection();
  setBulkActionParams();
});

function toggleBulkActionSection() {
  if ($('[data-behaviour="bulk-action-checkbox"]').is(':checked')) {
    $('[data-section="bulk-action"]').removeClass('hidden');
  } else {
    $('[data-section="bulk-action"]').addClass('hidden');
  }
}

export function setBulkActionParams() {
  const selectedIds = $('[data-behaviour="bulk-action-checkbox"]:checked').map(function() {
    return $(this).data('ar-object-id');
  }).get();

  const bulkActionForm = '[data-section="bulk-action"] form';
  $(bulkActionForm).each(function() {
    let input = $(this).find('[name="selected_ids"]');
    if (input.length === 0) {
      input = $('<input>').attr({
        type: 'hidden',
        name: 'selected_ids'
      }).appendTo(this);
    }
    input.val(selectedIds.join(','));
  });
}