namespace :game_intelligence do
  desc "Preview explicit expansion-to-parent corrections; set APPLY=1 to update links without collected snapshots"
  task repair_addon_links: :environment do
    apply = ENV["APPLY"] == "1"
    results = GameIntelligence::RepairAddonLinks.new.call(apply: apply)
    results.each { |result| puts result.inspect }
    puts "#{apply ? 'Updated' : 'Preview'}: #{results.size}"
  end
end
