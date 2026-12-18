module GameIntelligence
  class PersistResult
    def initialize(profile:, result:, observed_at:)
      @profile = profile
      @result = result
      @observed_at = observed_at
    end

    def call
      (result.metrics || {}).each do |key, (value, unit)|
        definition = GameMetricDefinition.find_or_create_by!(key: key) do |record|
          record.name = key.humanize
          record.unit = unit
        end
        raise Collectors::Error, "Metric unit mismatch for #{key}" unless definition.unit == unit

        GameMetricObservation.find_or_create_by!(
          game_source_profile: profile, game_metric_definition: definition, observed_at: observed_at
        ) { |record| record.value = value }
      end

      Array(result.events).each do |attributes|
        event = GameEvent.find_or_initialize_by(game_source_profile: profile, external_id: attributes.fetch(:external_id))
        event.assign_attributes(attributes.merge(game: profile.game))
        event.save!
      end

      Array(result.reviews).each do |attributes|
        review = GameReviewExcerpt.find_or_initialize_by(game_source_profile: profile, external_id: attributes.fetch(:external_id))
        review.assign_attributes(attributes)
        review.save!
      end

      if result.profile_metadata.present?
        profile.with_lock { profile.update!(metadata: profile.metadata.merge(result.profile_metadata)) }
      end
    end

    private

    attr_reader :profile, :result, :observed_at
  end
end
