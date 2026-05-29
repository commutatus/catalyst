import { Controller } from "@hotwired/stimulus";
import { DESKTOP_BREAKPOINT } from "../constants/global";

export default class extends Controller {
  static targets = ["mobileToggle", "desktopToggle"];
  static values = {
    storageKey: { type: String, default: "cm_sidebar_collapsed" },
    expansionKey: { type: String, default: "cm_sidebar_expanded" },
  };

  connect() {
    this.restoreDesktopState();
    this.restoreExpandedMenus();
    this.updateDesktopToggleMeta();
    this.handleDocumentClick = this.handleDocumentClick.bind(this);
    document.addEventListener("click", this.handleDocumentClick);
    this.attachCollapseListeners();
    this.saveCurrentExpandedState();
    this.initMenuScroll();
  }

  disconnect() {
    document.removeEventListener("click", this.handleDocumentClick);
    this.disposeCollapsedPopovers();
    clearTimeout(this._scrollRestoreTimer);
    if (this._menuScrollHandler) {
      this._menuWrapper?.removeEventListener('scroll', this._menuScrollHandler);
      this._menuScrollHandler = null;
    }
  }

  get sidebar() {
    return this.element;
  }

  get adminContainer() {
    return document.querySelector(".cm-admin");
  }

  // Mobile toggle - slide in/out
  toggleMobile() {
    if (!this.hasMobileToggleTarget) return;

    const sidebar = this?.sidebar;
    const toggleButton = this?.mobileToggleTarget;
    const barsIcon = toggleButton?.querySelector(".fa-bars");
    const timesIcon = toggleButton?.querySelector(".fa-times");

    const isOpen = sidebar.classList.contains("open");
    sidebar.classList.toggle("open", !isOpen);

    if (sidebar.classList.contains("open")) {
      barsIcon?.classList.add("hidden");
      timesIcon?.classList.remove("hidden");
    } else {
      barsIcon?.classList.remove("hidden");
      timesIcon?.classList.add("hidden");
    }
  }

  // Desktop toggle - collapse to icons only
  toggleDesktop() {
    this.sidebar.classList.toggle("collapsed");
    this.adminContainer?.classList.toggle("sidebar-collapsed");
    this.updateDesktopToggleMeta();
    this.hideCollapsedPopovers();
    localStorage.setItem(
      this.storageKeyValue,
      this.sidebar.classList.contains("collapsed"),
    );
  }

  toggleCollapsedPopover(event) {
    if (!this.isDesktopCollapsed()) return;

    const trigger = event.currentTarget;
    const popover = this.getPopover(trigger);
    if (!popover) return;

    event.preventDefault();

    const isOpen = Boolean(trigger.getAttribute("aria-describedby"));
    this.hideCollapsedPopovers();

    if (!isOpen) {
      popover.show();
    }
  }

  getPopover(trigger) {
    const bootstrap = window.bootstrap;
    if (!bootstrap?.Popover) return null;

    return bootstrap.Popover.getOrCreateInstance(trigger, {
      html: true,
      sanitize: false,
      trigger: "manual",
      placement: "right",
      customClass: "cm-sidebar-popover",
      content: trigger.dataset.sidebarPopoverContent || "",
    });
  }

  hideCollapsedPopovers() {
    const bootstrap = window.bootstrap;
    if (!bootstrap?.Popover) return;

    this.sidebar
      ?.querySelectorAll("[data-sidebar-has-children='true']")
      ?.forEach((trigger) => bootstrap.Popover.getInstance(trigger)?.hide());
  }

  disposeCollapsedPopovers() {
    const bootstrap = window.bootstrap;
    if (!bootstrap?.Popover) return;

    this.sidebar
      ?.querySelectorAll("[data-sidebar-has-children='true']")
      ?.forEach((trigger) => bootstrap.Popover.getInstance(trigger)?.dispose());
  }

  handleDocumentClick(event) {
    if (!this.isDesktopCollapsed()) return;
    if (this.sidebar?.contains(event.target)) return;

    this.hideCollapsedPopovers();
  }

  isDesktopCollapsed() {
    return (
      window.innerWidth >= DESKTOP_BREAKPOINT &&
      this.sidebar.classList.contains("collapsed")
    );
  }

  // Restore collapsed state from localStorage on page load
  restoreDesktopState() {
    if (window.innerWidth < DESKTOP_BREAKPOINT) return;

    const isCollapsed = localStorage.getItem(this.storageKeyValue) === "true";
    if (isCollapsed) {
      this.sidebar.classList.add("collapsed");
      this.adminContainer?.classList?.add("sidebar-collapsed");
    }
  }

  updateDesktopToggleMeta() {
    if (!this.hasDesktopToggleTarget) return;

    const label = this.sidebar.classList.contains("collapsed")
      ? "Open sidebar"
      : "Close sidebar";

    this.desktopToggleTarget.setAttribute("title", label);
    this.desktopToggleTarget.setAttribute("aria-label", label);
  }

  // Persist expanded parent menus across page loads
  attachCollapseListeners() {
    this.sidebar
      ?.querySelectorAll('[data-bs-toggle="collapse"]')
      ?.forEach((trigger) => {
        const collapseId = trigger.getAttribute("data-cm-nav-id");
        const collapseElement = document.querySelector(collapseId);

        if (!collapseElement) return;

        collapseElement.addEventListener("shown.bs.collapse", () => {
          this.saveExpandedMenu(collapseId, true);
          this.updateArrow(trigger, true);
        });

        collapseElement.addEventListener("hidden.bs.collapse", () => {
          this.saveExpandedMenu(collapseId, false);
          this.updateArrow(trigger, false);
        });

        // Set initial arrow state
        this.updateArrow(trigger, collapseElement.classList.contains("show"));
      });
  }

  updateArrow(trigger, isExpanded) {
    const arrowIcon = trigger.querySelector(".sidebar-dropdown-svg");
    if (arrowIcon) {
      arrowIcon.classList.toggle("fa-chevron-down", isExpanded);
      arrowIcon.classList.toggle("fa-chevron-right", !isExpanded);
    }
  }

  saveExpandedMenu(menuId, isExpanded) {
    const expandedMenus = this.getExpandedMenus();

    if (isExpanded) {
      expandedMenus.add(menuId);
    } else {
      expandedMenus.delete(menuId);
    }

    localStorage.setItem(
      this.expansionKeyValue,
      JSON.stringify(Array.from(expandedMenus)),
    );
  }

  getExpandedMenus() {
    const stored = localStorage.getItem(this.expansionKeyValue);
    return new Set(stored ? JSON.parse(stored) : []);
  }

  saveCurrentExpandedState() {
    const expandedMenus = this.getExpandedMenus();
    this.sidebar
      ?.querySelectorAll("[data-cm-nav-id].show")
      ?.forEach((collapseElement) => {
        if (!collapseElement.id) return;
        expandedMenus.add("#" + collapseElement.id);
      });
    localStorage.setItem(
      this.expansionKeyValue,
      JSON.stringify(Array.from(expandedMenus)),
    );
  }

  initMenuScroll() {
    this._menuWrapper = this.element.querySelector('.cm-sidebar__menu-wrapper');
    if (!this._menuWrapper) return;

    const saved = sessionStorage.getItem('cm_sidebar_scroll');
    if (saved) {
      const pos = parseInt(saved, 10);
      if (isNaN(pos)) return;
      this._menuWrapper.scrollTop = pos;
      // Re-apply after Bootstrap collapse animation (300ms) in case scrollHeight increased
      this._scrollRestoreTimer = setTimeout(() => {
        if (this._menuWrapper.scrollTop !== pos) this._menuWrapper.scrollTop = pos;
      }, 300);
    }

    this._menuScrollHandler = () => sessionStorage.setItem('cm_sidebar_scroll', this._menuWrapper.scrollTop);
    this._menuWrapper.addEventListener('scroll', this._menuScrollHandler, { passive: true });
  }

  restoreExpandedMenus() {
    const expandedMenus = this.getExpandedMenus();
    const bootstrap = window.bootstrap;

    if (!bootstrap?.Collapse) return;

    expandedMenus.forEach((menuId) => {
      const collapseElement = document.querySelector(menuId);
      if (collapseElement && !collapseElement.classList.contains("show")) {
        const collapseInstance = new bootstrap.Collapse(collapseElement, {
          toggle: false,
        });
        collapseInstance.show();
      }
    });
  }
}
