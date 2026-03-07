import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["template", "container", "wrapper"]
  static values = {
    wrapperClass: { type: String, default: "nested-fields" },
    animate: { type: Boolean, default: true },
    association: { type: String },
    insertionNode: { type: String },
    insertionMethod: { type: String, default: "append" }
  }

  connect() {
    this.wrapperClassValue = this.data.get("wrapperClass") || "nested-fields"
    
    // Hide any fields that are already marked for destruction
    this.hideAlreadyDestroyedFields()
  }

  hideAlreadyDestroyedFields() {
    const wrappers = this.element.querySelectorAll(`.${this.wrapperClassValue}`)
    wrappers.forEach(wrapper => {
      const destroyField = wrapper.querySelector('input[name*="_destroy"]') || 
                          wrapper.querySelector('.destroy-field')
      
      if (destroyField && destroyField.value === '1') {
        wrapper.style.display = 'none'
      }
    })
  }

  add(event) {
    event.preventDefault()
    
    const content = this.templateTarget.innerHTML.replace(/NEW_RECORD/g, new Date().getTime())
    const wrapper = document.createElement('div')
    wrapper.className = this.wrapperClassValue
    wrapper.innerHTML = content
    
    // Find insertion node
    let insertionNode = this.containerTarget
    if (this.insertionNodeValue) {
      insertionNode = document.querySelector(this.insertionNodeValue)
    }
    
    if (this.animateValue) {
      wrapper.style.opacity = '0'
      wrapper.style.transform = 'translateY(-10px)'
      
      if (this.insertionMethodValue === 'append') {
        insertionNode.appendChild(wrapper)
      } else {
        insertionNode.insertBefore(wrapper, insertionNode.firstChild)
      }
      
      // Animate in
      requestAnimationFrame(() => {
        wrapper.style.transition = 'all 0.3s ease-out'
        wrapper.style.opacity = '1'
        wrapper.style.transform = 'translateY(0)'
      })
    } else {
      if (this.insertionMethodValue === 'append') {
        insertionNode.appendChild(wrapper)
      } else {
        insertionNode.insertBefore(wrapper, insertionNode.firstChild)
      }
    }
    
    // Focus first input in new field
    const firstInput = wrapper.querySelector('input, select, textarea')
    if (firstInput) {
      firstInput.focus()
    }
    
    // Dispatch event for any listeners
    this.dispatch('added', { detail: { wrapper, content } })
    
    // Initialize any controllers in the new content
    if (window.Stimulus) {
      window.Stimulus.controllers.forEach(controller => {
        if (controller.connect) {
          controller.connect()
        }
      })
    }
  }

  remove(event) {
    event.preventDefault()
    
    // Find the wrapper - look for tr.nested-fields or div.nested-fields
    const wrapper = event.target.closest('tr.nested-fields') || 
                   event.target.closest('div.nested-fields') ||
                   event.target.closest(`.${this.wrapperClassValue}`)
    if (!wrapper) return
    
    const destroyField = wrapper.querySelector('input[name*="_destroy"]') || 
                        wrapper.querySelector('.destroy-field')
    
    if (destroyField) {
      // Mark for deletion (Rails nested attributes pattern)
      destroyField.value = '1'
      
      if (this.animateValue) {
        wrapper.style.transition = 'all 0.3s ease-out'
        wrapper.style.opacity = '0'
        wrapper.style.transform = 'translateY(-10px)'
        
        setTimeout(() => {
          wrapper.style.display = 'none'
        }, 300)
      } else {
        wrapper.style.display = 'none'
      }
    } else {
      // Completely remove if no _destroy field
      if (this.animateValue) {
        wrapper.style.transition = 'all 0.3s ease-out'
        wrapper.style.opacity = '0'
        wrapper.style.transform = 'translateY(-10px)'
        
        setTimeout(() => {
          wrapper.remove()
        }, 300)
      } else {
        wrapper.remove()
      }
    }
    
    // Dispatch event for any listeners
    this.dispatch('removed', { detail: { wrapper } })
  }

  // Clone functionality for nested forms
  clone(event) {
    event.preventDefault()
    
    const wrapper = event.target.closest(`.${this.wrapperClassValue}`)
    if (!wrapper) return
    
    const clone = wrapper.cloneNode(true)
    
    // Reset form fields in clone
    clone.querySelectorAll('input, select, textarea').forEach(field => {
      if (field.type === 'checkbox' || field.type === 'radio') {
        field.checked = false
      } else if (field.type !== 'hidden') {
        field.value = ''
      }
    })
    
    // Reset destroy field
    const destroyField = clone.querySelector('input[name*="_destroy"]')
    if (destroyField) {
      destroyField.value = 'false'
    }
    
    // Update IDs and names to avoid conflicts
    const timestamp = new Date().getTime()
    clone.querySelectorAll('[id], [name]').forEach(field => {
      if (field.id) {
        field.id = field.id.replace(/\d+/, timestamp)
      }
      if (field.name) {
        field.name = field.name.replace(/\d+/, timestamp)
      }
    })
    
    // Insert clone after original
    wrapper.parentNode.insertBefore(clone, wrapper.nextSibling)
    
    // Focus first input in clone
    const firstInput = clone.querySelector('input, select, textarea')
    if (firstInput) {
      firstInput.focus()
    }
    
    this.dispatch('cloned', { detail: { original: wrapper, clone } })
  }

  // Reorder functionality for sortable nested forms
  reorder(event) {
    const wrappers = this.containerTarget.querySelectorAll(`.${this.wrapperClassValue}`)
    wrappers.forEach((wrapper, index) => {
      const positionField = wrapper.querySelector('input[name*="position"]')
      if (positionField) {
        positionField.value = index
      }
    })
  }

  // Toggle between table and grid view
  toggleView(event) {
    event.preventDefault()
    const view = event.currentTarget.dataset.view
    const table = this.element.querySelector('.nested-form-table')
    
    if (view === 'grid') {
      table.classList.add('grid-table')
    } else {
      table.classList.remove('grid-table')
    }
    
    // Update active button
    this.element.querySelectorAll('[data-toggle="nested-form-view"]').forEach(btn => {
      btn.classList.remove('active')
    })
    event.currentTarget.classList.add('active')
  }
}
