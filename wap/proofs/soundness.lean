set_option autoImplicit false

namespace Wap.Soundness

universe u v w

theorem implication_chain {Premise Intermediate Conclusion : Prop}
    (first : Premise → Intermediate) (second : Intermediate → Conclusion) :
    Premise → Conclusion := fun evidence => second (first evidence)

theorem acceptance_sound (accepts checks : Prop → Prop)
    (accepted_is_checked : ∀ p, accepts p → checks p)
    (checked_is_true : ∀ p, checks p → p) :
    ∀ p, accepts p → p :=
  fun p => implication_chain (accepted_is_checked p) (checked_is_true p)

theorem soundness_excludes_false (accepts : Prop → Prop)
    (sound : ∀ p, accepts p → p) : ¬ accepts False := sound False

theorem stage_preservation {Source : Type u} {Intermediate : Type v} {Target : Type w}
    (source_ok : Source → Prop) (intermediate_ok : Intermediate → Prop)
    (target_ok : Target → Prop) (first : Source → Intermediate) (second : Intermediate → Target)
    (first_preserves : ∀ source, source_ok source → intermediate_ok (first source))
    (second_preserves : ∀ middle, intermediate_ok middle → target_ok (second middle)) :
    ∀ source, source_ok source → target_ok (second (first source)) :=
  fun source => implication_chain (first_preserves source) (second_preserves (first source))

theorem certificate_reuse {Certificate : Type u} {Statement : Type v}
    (trusted : Certificate → Prop) (applicable : Certificate → Statement → Prop)
    (checked meaning : Statement → Prop)
    (producer_checked : ∀ certificate statement,
      trusted certificate → applicable certificate statement → checked statement)
    (checked_is_true : ∀ statement, checked statement → meaning statement)
    (certificate : Certificate) (statement : Statement) :
    trusted certificate → applicable certificate statement → meaning statement :=
  fun origin => implication_chain (producer_checked certificate statement origin) (checked_is_true statement)

end Wap.Soundness
