namespace :sample_task do
  desc "Sample task to demonstrate Rake"
  task :hello do
    puts "Hello, this is a sample Rake task!"
  end

  desc "Sample task to demonstrate Rake with arguments"
  task :greet, [:name] do |t, args|
    name = args[:name] || "World"
    puts "Hello, #{name}!"
  end

  desc "Sample task to demonstrate Rake with a namespace"
  namespace :nested do
    desc "Nested sample task"
    task :hello do
      puts "Hello from the nested namespace!"
    end
  end
end
