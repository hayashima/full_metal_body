module FullMetalBody
  module Internal

    class InputStringValidator < ActiveModel::EachValidator

      DEFAULT_MAX_LENGTH = 1024
      ERROR_VALUE_MAX_BYTES = 1024

      # Validates validator options during ActiveModel::EachValidator initialization.
      # @raise [ArgumentError] if an option has an invalid value or type
      def check_validity!
        if options.key?(:max_length) && !options[:max_length].nil?
          value = options[:max_length]
          raise ArgumentError, ":max_length must be a non-negative Integer" unless value.is_a?(Integer) && value >= 0
        end

        return unless options.key?(:pattern)

        value = options[:pattern]
        raise ArgumentError, ":pattern must be a String" unless value.is_a?(String)

        Regexp.new(value)
        @pattern =
          begin
            Regexp.new("\\A(?:#{value})\\z")
          rescue RegexpError
            # In extended mode, a trailing comment can consume the closing anchor.
            # Retry with a newline so the anchor is parsed after the comment.
            Regexp.new("\\A(?:#{value}\n)\\z")
          end
      rescue RegexpError => error
        raise ArgumentError, ":pattern must be a valid regular expression (#{error.message})"
      end

      def validate_each(record, attribute, value)
        return if value.nil?

        if value.is_a?(Array)
          value.each do |v|
            validate_value(record, attribute, v.dup)
          end
        else
          validate_value(record, attribute, value.dup)
        end
      end

      def validate_value(record, attribute, value)
        max_length = options[:max_length] || DEFAULT_MAX_LENGTH

        # type
        unless value.is_a? String
          return record.errors.add(attribute, :wrong_type, value: value)
        end

        # length
        if value.size > max_length
          return record.errors.add(attribute, :too_long, value: byteslice(value), count: value.size)
        end

        # encoding
        original_encoding = value.encoding.name
        unless value.force_encoding('UTF-8').valid_encoding?
          return record.errors.add(attribute, :wrong_encoding, value: byteslice(value), encoding: original_encoding)
        end

        if @pattern && !@pattern.match?(value)
          record.errors.add(attribute, :invalid_format, value: byteslice(value))
        end

        # cntrl
        # Replace and delete line feed codes and horizontal tabs (vertical tabs are not)
        value = value.gsub(/\R|\t/, '')
        if /[[:cntrl:]]/.match?(value)
          record.errors.add(attribute, :include_cntrl, value: byteslice(value))
        end
      end

      def byteslice(value)
        value.byteslice(0, ERROR_VALUE_MAX_BYTES).scrub
      end

    end
  end
end
