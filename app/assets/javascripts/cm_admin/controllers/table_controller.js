import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["filter"]

    connect() {
        this.filterTimeout = null
    }

    sort(event) {
        const column = event.currentTarget.dataset.dynamicTableColumnParam
        const direction = event.currentTarget.dataset.dynamicTableDirectionParam

        this.updateQueryParams({
            sort_column: column,
            sort_direction: direction,
            page: 1 // Reset to first page on sort
        })
    }

    filter(event) {
        this.submitForm(event.target.form)
    }

    debouncedFilter(event) {
        if (this.filterTimeout) clearTimeout(this.filterTimeout)

        this.filterTimeout = setTimeout(() => {
            this.submitForm(event.target.form)
        }, 300)
    }

    applyFilters(event) {
        event.preventDefault()
        this.submitForm(event.target)
    }

    resetFilters(event) {
        event.preventDefault()

        // Clear all filter inputs
        this.filterTargets.forEach(filter => {
            if (filter.type === "select-multiple") {
                Array.from(filter.options).forEach(option => option.selected = false)
            } else {
                filter.value = ""
            }
        })

        // Submit the form with cleared filters
        this.submitForm(event.target.closest("form"))
    }

    executeAction(event) {
        const actionName = event.currentTarget.dataset.dynamicTableActionParam
        const recordId = event.currentTarget.dataset.dynamicTableRecordIdParam

        // Emit a custom event that can be handled by parent controllers
        const actionEvent = new CustomEvent("dynamicTable:action", {
            bubbles: true,
            detail: { action: actionName, recordId: recordId }
        })

        this.element.dispatchEvent(actionEvent)
    }

    submitForm(form) {
        const url = new URL(window.location)
        const formData = new FormData(form)

        // Clear existing query params
        url.search = ""

        // Add form data to query string
        for (const [key, value] of formData.entries()) {
            if (value) {
                url.searchParams.append(key, value)
            }
        }

        // Add page param if it exists in current URL
        const currentPage = new URLSearchParams(window.location.search).get("page")
        if (currentPage) {
            url.searchParams.append("page", currentPage)
        }

        // Navigate to the new URL
        window.history.pushState({}, "", url)

        // Reload only this table using Turbo
        Turbo.visit(url.toString(), { frame: this.element.id })
    }

    updateQueryParams(params) {
        const url = new URL(window.location)

        Object.entries(params).forEach(([key, value]) => {
            if (value) {
                url.searchParams.set(key, value)
            } else {
                url.searchParams.delete(key)
            }
        })

        window.history.pushState({}, "", url)

        // Reload only this table using Turbo
        Turbo.visit(url.toString(), { frame: this.element.id })
    }
}