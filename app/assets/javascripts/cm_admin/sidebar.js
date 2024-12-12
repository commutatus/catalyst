// app/javascript/packs/sidebar.js
$(document).on('turbo:load', function() {  
    const sidebar = $('.cm-sidebar');
    if (sidebar.length) {
      const expandedSections = JSON.parse(localStorage.getItem('expandedSections')) || [];
      expandedSections.forEach(id => {
        const section = $('#' + id);
        if (section.length) {
          section.each(function() {
            $(this).addClass('show');
          });
        }
      });
  
      sidebar.on('click', '[data-bs-toggle="collapse"]', function(event) {
        event.preventDefault();
        const targetId = $(this).attr('href').substring(1);
        const target = $('#' + targetId);
        const anchor = $(target.find('a')[0]);
        if (target.length) {
          let expandedSections = JSON.parse(localStorage.getItem('expandedSections')) || [];
          if (anchor.hasClass('collapsed')) {
            target.removeClass('show');
            expandedSections = expandedSections.filter(id => id !== targetId);
          } else {
            target.addClass('show');
            if (!expandedSections.includes(targetId)) {
              expandedSections.push(targetId);
            }
          }
          localStorage.setItem('expandedSections', JSON.stringify(expandedSections));
        }
      });
    }
  });