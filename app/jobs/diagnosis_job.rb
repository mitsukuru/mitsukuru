class DiagnosisJob < ApplicationJob
  queue_as :default

  def perform(diagnosis_id, use_ai: true)
    diagnosis = Diagnosis.find_by(id: diagnosis_id)
    return if diagnosis.nil? || diagnosis.finished?

    Diagnostics::Runner.new(diagnosis, use_ai: use_ai).call
  end
end
