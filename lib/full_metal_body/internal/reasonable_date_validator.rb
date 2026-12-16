module FullMetalBody
  module Internal

    class ReasonableDateValidator < ActiveModel::EachValidator

      # Validates validator options during ActiveModel::EachValidator initialization.
      # @raise [ArgumentError] if an option has an invalid value or type
      def check_validity!
        format = options[:format]
        if options.key?(:format) && !format.nil?
          raise ArgumentError, ":format must be a String" unless format.is_a?(String)

          validate_format!(format)
        end

        @minimum_date = parse_bound!(:minimum, options[:minimum])
        @maximum_date = parse_bound!(:maximum, options[:maximum])
        if @minimum_date && @maximum_date && @minimum_date > @maximum_date
          raise ArgumentError, ":minimum must be on or before :maximum"
        end
      end

      def validate_each(record, attribute, value)
        return if value.blank?

        date = value.is_a?(Date) ? value : parse_date(value)
        unless date && date_within_bounds?(date)
          record.errors.add(attribute, :not_reasonable_date, value: value)
        end
      end

      def parse_date(value)
        return unless value.is_a?(String)

        if options[:format]
          components = Date._strptime(value, options[:format])
          return unless components && (components.key?(:year) || components.key?(:cwyear))

          date = Date.strptime(value, options[:format])
          return date if date.strftime(options[:format]) == value

          return
        end

        return unless value.match?(%r{\A\d{4}/\d{1,2}/\d{1,2}\z|\A\d{4}-\d{1,2}-\d{1,2}\z})

        Date.parse(value)
      rescue ArgumentError, TypeError
        nil
      end

      def date_within_bounds?(date)
        return true unless @minimum_date || @maximum_date

        (@minimum_date..@maximum_date).cover?(date)
      end

      def validate_format!(format)
        sample_date = Date.new(2000, 1, 2)
        formatted_date = sample_date.strftime(format)
        Date.strptime(formatted_date, format)
        components = Date._strptime(formatted_date, format)
        return if components && (components.key?(:year) || components.key?(:cwyear))

        raise ArgumentError, ":format must include a year directive"
      rescue ArgumentError, TypeError => error
        raise error if error.message == ":format must include a year directive"

        raise ArgumentError, ":format must be a valid date format (#{error.message})"
      end

      def parse_bound!(bound_name, value)
        return if value.nil?

        unless value.is_a?(String)
          raise ArgumentError, ":#{bound_name} must be an ISO 8601 date String"
        end

        begin
          Date.iso8601(value)
        rescue ArgumentError, TypeError => error
          raise ArgumentError, ":#{bound_name} must be a valid ISO 8601 date (#{error.message})"
        end
      end

    end
  end
end
