class AddCommutatusRole < ActiveRecord::Migration[8.0]
    def up
      # Check if the role already exists to avoid duplicates
      return if CmRole.exists?(name: 'Commutatus')
  
      # Create the Commutatus role with root access level
      commutatus_role = CmRole.new(
        name: 'Commutatus',
        access_level: :root,
        default_redirect_path: '/cm_admin/users'
      )
      
      commutatus_role.save!(validate: false)
  
      ['User', 'CmRole'].each do |model|
        ['index', 'show', 'new', 'edit', 'update', 'destroy', 'history', 'export','permissions', 'create_role_permission'].each do |action_name|
          commutatus_role.cm_permissions.where(ar_model_name: model, action_name: action_name).first_or_create!
        end
      end
      
      puts 'Created & Configured Commutatus role successfully'
    end
  
    def down
      commutatus_role = CmRole.find_by(name: 'Commutatus')
      commutatus_role&.cm_permissions&.destroy_all
      commutatus_role&.destroy
      
      puts 'Removed Commutatus role successfully'
    end
  end
  